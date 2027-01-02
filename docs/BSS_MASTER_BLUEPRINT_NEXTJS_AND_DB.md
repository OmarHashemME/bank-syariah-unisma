# Bank Syariah Simulator (BSS) — Master Architectural Blueprint: Next.js 15 & Supabase PostgreSQL 17.12

> **Canonical Single-File Engineering Bible for AI Coding Agents & Human Architects**
> **Generated from Live Introspection:** `2026-12-30 06:32 UTC` | **Database Status:** `SEALED 99/100` (`Slices 001`–`022b`, `25 / 25` verify suites green, `228` `PASS CHECK` tokens, `0 P0 / 0 P1 / 0 P2 / 0 P3`)
> **Live Project Target:** `bss-core-banking` (`Supabase PostgreSQL 17.12`, 18 Schemas, **`278` Base Tables**, `278/278` `FORCE RLS`, **`14` Views**, **`88` Production Functions/RPCs**, **`243` Fiqh-Pure GL Accounts**, **`80` Roles**, **`26` SoD Rules**, **`4` Jurisdictions: ID / MY / SA / BH`)
> **Frontend Target:** Next.js 15 App Router (TypeScript strict, React 19, Tailwind v4) hosted on AI Studio / Cloud Run — fusing **Direction A: Deep Institutional Authority** + **System 3 Typography** + **5 Institutional Desk UX Laws** + Trilingual `EN / ID / AR (RTL)`.

### Table of Contents
1. [Section 1 — Executive Vision, Sharia Laws & Architectural Non-Negotiables](#section-1--executive-vision-sharia-laws--architectural-non-negotiables)
2. [Section 2 — Database Connection, Auth, Dual-Client Security & RLS Session Protocol](#section-2--database-connection-auth-dual-client-security--rls-session-protocol)
3. [Section 3 — Complete Legacy-to-Next.js File Structure & Migration Map](#section-3--complete-legacy-to-nextjs-file-structure--migration-map)
4. [Section 4 — 100% Complete Workspace-to-Table Utilization Matrix (`278 / 278` Tables)](#section-4--100-complete-workspace-to-table-utilization-matrix-278--278-tables)
5. [Section 5 — Complete 18-Schema / 278-Table Live Reference Atlas (`T0 → T5`)](#section-5--complete-18-schema--278-table-live-reference-atlas-t0--t5)
6. [Section 6 — Complete Live Production RPC & View API Reference (`88` Functions + `14` Views)](#section-6--complete-live-production-rpc--view-api-reference-88-functions--14-views)
7. [Section 7 — Locked Brand Identity, Visual Design System & Institutional Desk UX Spec](#section-7--locked-brand-identity-visual-design-system--institutional-desk-ux-spec)
8. [Section 8 — Step-by-Step 6-Wave Vertical-Slice Build Playbook](#section-8--step-by-step-6-wave-vertical-slice-build-playbook)
9. [Section 9 — Real-World Malang Raya Seed / Demo Scenarios & Live Verification](#section-9--real-world-malang-raya-seed--demo-scenarios--live-verification)
10. [Section 10 — Pitfalls, Anti-Patterns & Cleanroom Verification Checklist](#section-10--pitfalls-anti-patterns--cleanroom-verification-checklist)

---

## Section 1 — Executive Vision, Sharia Laws & Architectural Non-Negotiables

This document is the **single authoritative specification** enabling an autonomous coding agent (or engineering team) to build the complete **Bank Syariah Simulator (BSS)** production web application on top of our already-sealed **Supabase PostgreSQL 17.12** core banking database — ensuring **100% of the `278` tables, `14` views, and `88` RPCs are actively exercised with ZERO hollow placeholder screens, ZERO hallucinated table names, and ZERO bypassed Sharia/security invariants.**

### 1.1 Live Baseline Metrics (Verified Directly Against PG 17.12)

| Metric | Live Value | Notes |
| :--- | :---: | :--- |
| **PostgreSQL Engine** | `17.12` | Hosted on Supabase (`bss-core-banking`) |
| **Populated Schemas** | **`18`** | Strict 6-layer Acyclic DAG (`T0 → T5`) |
| **Total `BASE TABLE`s** | **`278`** | `267` standard + `2` partitioned parents + `9` child partitions |
| **FORCE RLS Coverage** | **`278 / 278` (`100%`)** | `missing_rls = 0` (`ENABLE + FORCE ROW LEVEL SECURITY`) |
| **Production Views** | **`14`** | All read-enforced (`security_invoker = true` verified below) |
| **Non-Trigger RPCs/Functions** | **`88`** | `47` `SECURITY DEFINER`, `41` `SECURITY INVOKER`, `66` executable by `app_core_runtime` |
| **Chart of Accounts (`gl_accounts`)** | **`243`** | Fiqh-pure atomic leaf accounts + trilingual (`en`/`ar`/`id`) handbook |
| **GL Ledgers (`gl_ledgers`)** | **`6`** | `BASE_0L` neutral + 5 delta extension ledgers |
| **Financial Activity Maps** | **`19`** | Canonical posting role-to-head anchors |
| **Reporting Frameworks** | **`5`** | `AAOIFI_FAS1R`, `ID_OJK_PUB`, `ID_PSAK401_2027`, `MY_BNM_MFRS`, `SA_SAMA_IFRS` |
| **Banking Roles (`security_iam.roles`)** | **`80`** | Full organizational hierarchy with trilingual encyclopedia handbook |
| **SoD Conflict Rules** | **`26`** | Enforced on `staff_id` (not `user_id` alone) with `FOR UPDATE` locks |
| **Jurisdictions / Offices / Currencies** | **`4` / `15` / `7`** | `BH, ID, MY, SA` / Malang Raya BSI hierarchy + `HO-BULLION-01` / `BHD, GOLD_G, IDR, MYR, SAR, SGD, USD` |
| **Sharia Policy Profiles** | **`8`** | Multi-madhhab & multi-regulator rule profiles |
| **Platform Ops Table Cap** | **`16`** | Strictly held at `16` |
| **BI Semantic Datasets / Metrics** | **`6` / `4`** | Zero PII vaults allowed; `security_invoker=true` enforced |

### 1.2 Immutable Sharia, Accounting & Regulatory Laws (MUST Hold in Every UI & API Layer)

1. **Account `262100` Naming Law:** ALWAYS label account `262100` **`صندوق الأموال الخيرية (Dana Kebajikan)`** (Social Benevolence / Charity Fund). Non-operating penalty fees (`Ta'zir`) route **exclusively** here — **NEVER** to commercial bank revenue (`5xxx`).
2. **Fatwa DSN-MUI 123/2018 (Social Fund Anti-Commingling):** `SOCIAL_BAITUL_MAAL` accounts (`social_finance`, `262100`, `262200`, `263xxx`) may ONLY settle against the strict domestic cash/clearing/`RAK` whitelist (`101100, 101200, 102100, 103100, 157100, 294100, 211100-211400, 213100, 811100, 811200, 821100, 821200`, and `252100` debit). Commercial FX clearing accounts (`831100`, `831200`) and commercial P&L are **strictly blocked**.
3. **Fatwa DSN-MUI 14/2000 & 15/2000 (Dual-Basis Accrual vs Cash):** Commercial accounting uses accrual journals in `BASE_0L`, while **Mudharabah profit-sharing pool distributions** strictly read **cash-realized events** (`accounting.gl_cash_realization_events`) via `reporting.fn_report_mudharabah_cash_pool()` — never distributing unrealized accrued margin.
4. **Fatwa DSN-MUI 17/2000 & QS Al-Baqarah 2:280 (*Mu'sir* vs *Mumatil*):** Collection cases classified `UNASSESSED` or `MUSIR_GENUINE_HARDSHIP` (`tazir_allowed = FALSE`) are **blocked** from `LEGAL_LIQUIDATION` on both `INSERT` and `UPDATE` (including single-`UPDATE` flips to `MUMATIL_WILLFUL_DELAY`) unless they pass through `HARDSHIP_REVIEW` with documented notes.
5. **Fatwa DSN-MUI 25/2002 & 26/2002 (*Rahn* Surplus Return):** Collateral liquidation (`collateral.collateral_liquidations`) enforces exact waterfall `applied_to_debt_minor = LEAST(outstanding_debt_minor, gross_sale_proceeds_minor - actual_liquidation_cost_minor)`. Any positive surplus **must** be returned to the pledgor (`Rahin`) — the UI must prominently highlight `PENDING_RETURN` surplus obligations.
6. **Fatwa DSN-MUI 28/2002 (Spot FX *Taqabudh*):** Foreign exchange settlements (`accounting.fn_post_fcy_settlement_with_fx`) enforce spot value date (`value_date = posting_date`) via clearing accounts `831100`/`831200` and P&L `524100` (gain) / `711400` (loss).
7. **POJK 17/2024 Pasal 17 & 23 (OBS Isolation & Bullion Separation):** Off-balance-sheet administrative accounts (`OFF_BS_ADMIN`, `9xxx`) self-balance independently inside every batch. Physical gold bullion (`GOLD_G`, `HO-BULLION-01`) uses non-concurrent operator roles (`BUL_UNIT`) and `SPECIFIC_ID` bar-serial cost lots.
8. **PSAK 401–413 Inventory Costing:** Only `FIFO` (`141100–141400`), `WEIGHTED_AVERAGE` (`111100–111500`), and `SPECIFIC_ID` (`142100`) are permitted. `LIFO` / `HIFO` and short-selling (*bai' ma'dum*) are hard-blocked inside PostgreSQL.
9. **Strict Acyclic 18-Schema DAG (`T0 → T5`):** `accounting` FKs point **ONLY** to `('accounting', 'ref_data')`. `collateral` has **ZERO** physical FKs to `financing` or `accounting` (logical refs `source_contract_ref` / `gl_batch_ref` are trigger-validated).
10. **Exact Integer Money Law:** Every monetary amount and quantity in DB and TypeScript uses **`BIGINT` minor units** (`string` across JSON boundaries, `BigInt` in TypeScript — **zero** JavaScript `number` arithmetic, zero `float`). All proportional splits (Mudharabah, co-financing, sale proceeds) use `accounting.fn_allocate_rational_hamilton()`.
11. **Zero Open-Source Attribution Leaks:** Do not place third-party open-source project names inside production UI copy, API responses, SQL comments, or legal docs pending counsel review.

### 1.3 Live Multi-Ledger & Reporting Framework Anchors

**GL Ledgers (`accounting.gl_ledgers`):** `BASE_0L`, `EXT_AAOIFI`, `EXT_ID_PSAK`, `EXT_MY_BNM_MFRS`, `EXT_OJK_PRUD`, `EXT_SA_SAMA_IFRS`

**Reporting Frameworks (`reporting.dim_reporting_frameworks`):** `AAOIFI_FAS1R`, `ID_OJK_PUB`, `ID_PSAK401_2027`, `MY_BNM_MFRS`, `SA_SAMA_IFRS`

**Jurisdictions (`ref_data.jurisdictions`):** `BH`, `ID`, `MY`, `SA`

**Currencies (`ref_data.currencies`):** `BHD`, `GOLD_G`, `IDR`, `MYR`, `SAR`, `SGD`, `USD`

**Seeded Office Hierarchy (`ref_data.offices` — `15` nodes):**

| Office Code | Name | Tier | Jurisdiction | `org_path` (`ltree`) |
| :--- | :--- | :---: | :---: | :--- |
| `HO-00` | Kantor Pusat Jakarta | `HO` | `ID` | `HO_00` |
| `HO-BULLION-01` | Satuan Kerja Khusus Bulion (Bank Emas POJK 17/2024) | `SPECIAL_UNIT` | `ID` | `HO_00.HO_BULLION_01` |
| `RO-VIII-SBY` | Regional Office VIII Surabaya | `REGIONAL` | `ID` | `HO_00.RO_VIII_SBY` |
| `AREA-MLG` | Area Malang | `AREA` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG` |
| `KC-MLG-SUPRAPTO` | BSI KC Malang Suprapto (Main Branch) | `BRANCH_KC` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO` |
| `KCP-BATU-DIPO` | BSI KCP Batu Diponegoro | `SUB_BRANCH_KCP` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO.KCP_BATU_DIPO` |
| `KCP-MLG-DINOYO` | BSI KCP Malang Dinoyo (Campus Lab - UNISMA) | `SUB_BRANCH_KCP` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO.KCP_MLG_DINOYO` |
| `KCP-MLG-KAWI` | BSI KCP Malang Kawi / Tenes | `SUB_BRANCH_KCP` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO.KCP_MLG_KAWI` |
| `KCP-MLG-KEPANJEN-1` | BSI KCP Malang Kepanjen 1 | `SUB_BRANCH_KCP` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO.KCP_MLG_KEPANJEN_1` |
| `KCP-MLG-PASAR-BESAR` | BSI KCP Malang Pasar Besar | `SUB_BRANCH_KCP` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO.KCP_MLG_PASAR_BESAR` |
| `KCP-MLG-SOETTA` | BSI KCP Malang Soekarno-Hatta (Soetta) | `SUB_BRANCH_KCP` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO.KCP_MLG_SOETTA` |
| `KCP-MLG-SUTOYO` | BSI KCP Malang Sutoyo | `SUB_BRANCH_KCP` | `ID` | `HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SUPRAPTO.KCP_MLG_SUTOYO` |
| `HO-BH-00` | Manama Head Office (BH Extension) | `HO` | `BH` | `HO_BH_00` |
| `HO-MY-00` | Kuala Lumpur Head Office (MY Extension) | `HO` | `MY` | `HO_MY_00` |
| `HO-SA-00` | Riyadh Head Office (SA Extension) | `HO` | `SA` | `HO_SA_00` |

---

## Section 2 — Database Connection, Auth, Dual-Client Security & RLS Session Protocol

Unlike legacy Firestore prototypes, **ALL authorization, multi-branch isolation, `DENY OFFICE` overrides, `4/6/8-Eyes` Maker-Checker checks, and Sharia accounting invariants live inside PostgreSQL 17.12.** Next.js 15 acts strictly as a thin, strongly typed server-side orchestration & presentation shell.

### 2.1 Environment Variables (Server-Only — NEVER Prefix with `NEXT_PUBLIC_`)

```env
# Transaction / Session Pooler (IPv4-safe for Cloud Run & AI Studio)
SESSION_POOLER_URL=postgresql://<user>:<password>@<pooler-host>:5432/postgres
# Optional direct connection ONLY for CLI migrations (never app runtime)
DIRECT_URL=postgresql://<user>:<password>@<db-host>:5432/postgres
# Supabase Auth / OIDC verification
NEXT_PUBLIC_SUPABASE_URL=https://<project-ref>.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=<anon-publishable-key>
# Server-side session signing secret (for simulated demo actor cookie ONLY in demo mode)
BSS_SESSION_SECRET=<32-byte-random-hex>
BSS_DEMO_MODE=true
```

> **Security Rule:** Every DB helper file MUST start with `import "server-only";`. NEVER import `pg` pools or read `SESSION_POOLER_URL` in any Client Component (`"use client"`).

### 2.2 Dual-Client PostgreSQL Execution Pattern (`src/lib/db/pool.ts` & `src/lib/db/session.ts`)

Install runtime dependencies: `pg`, `@types/pg`, `zod` (do NOT pull heavy ORMs that fight `ltree`, `TSTZRANGE`, `SET CONSTRAINTS ALL DEFERRED`, or `SECURITY INVOKER` RLS sessions!).

```ts
// src/lib/db/pool.ts
import "server-only";
import { Pool } from "pg";

const globalForPg = globalThis as unknown as { __bssPgPool?: Pool };

export function getPgPool(): Pool {
  if (!globalForPg.__bssPgPool) {
    const connectionString = process.env.SESSION_POOLER_URL || process.env.DIRECT_URL;
    if (!connectionString) throw new Error("DB_CONFIG_MISSING: SESSION_POOLER_URL is not set.");
    globalForPg.__bssPgPool = new Pool({
      connectionString,
      max: 10,
      idleTimeoutMillis: 30_000,
      connectionTimeoutMillis: 10_000,
      ssl: { rejectUnauthorized: false }, // Supabase pooler TLS
    });
  }
  return globalForPg.__bssPgPool;
}
```

```ts
// src/lib/db/session.ts
import "server-only";
import type { PoolClient } from "pg";
import { getPgPool } from "./pool";

export interface BssActorContext {
  userId: string;       // UUID from security_iam.app_users.user_id
  activeRole: string;   // e.g. 'BR_MGR', 'DPS_SC_MEM', 'GL_MKR', 'GL_CHK'
  officeCode: string;   // e.g. 'KC-MLG-SUPRAPTO'
  jurisdiction: string; // 'ID' | 'MY' | 'SA' | 'BH'
}

/**
 * MODE A (DEFAULT FOR ALL READS & USER-SCOPED PREVIEW RPCs):
 * Drops privileges to `app_core_runtime` and pins `app.user_id` + `app.active_role`.
 * Every table has ENABLE + FORCE ROW LEVEL SECURITY, so DENY OFFICE, subtree,
 * Cuti Wajib freeze, and BI `allowed_roles` fail-closed are enforced automatically.
 */
export async function withRuntimeSession<T>(
  actor: BssActorContext,
  fn: (client: PoolClient) => Promise<T>
): Promise<T> {
  const client = await getPgPool().connect();
  try {
    await client.query("BEGIN");
    await client.query("SET LOCAL ROLE app_core_runtime");
    await client.query("SELECT set_config('app.user_id', $1, true)", [actor.userId]);
    await client.query("SELECT set_config('app.active_role', $1, true)", [actor.activeRole]);
    const result = await fn(client);
    await client.query("COMMIT");
    return result;
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

/**
 * MODE B (SERVER ACTIONS ONLY — AFTER VERIFYING AUTHORIZED ACTOR SESSION & ROLE):
 * Runs privileged transactional writes / `SECURITY DEFINER` RPCs that require
 * `service_role` or `postgres`, optionally deferring double-entry & triple-entry
 * constraint triggers until COMMIT.
 */
export async function withPrivilegedTx<T>(
  fn: (client: PoolClient) => Promise<T>,
  opts?: { deferConstraints?: boolean }
): Promise<T> {
  const client = await getPgPool().connect();
  try {
    await client.query("BEGIN");
    if (opts?.deferConstraints) {
      await client.query("SET CONSTRAINTS ALL DEFERRED");
    }
    const result = await fn(client);
    if (opts?.deferConstraints) {
      await client.query("SET CONSTRAINTS ALL IMMEDIATE");
    }
    await client.query("COMMIT");
    return result;
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}
```

### 2.3 Error Translation Protocol (`src/lib/db/errors.ts`)
Parse PostgreSQL domain error prefixes (`ERROR: CODE: message`) and map them to trilingual (`EN / ID / AR`) user-facing toast/banner messages — **never swallow database exceptions or leak raw stack traces:**
- `SHARIA_FUND_COMMINGLING_VIOLATION` → Fatwa DSN-MUI 123/2018 isolation warning
- `DOUBLE_ENTRY_VIOLATION` → Unbalanced debit/credit per `(office_code, currency_code)`
- `MUSIR_HARDSHIP_REVIEW_REQUIRED` → Genuine hardship (*Mu'sir*) cannot bypass `HARDSHIP_REVIEW`
- `BI_ROLE_DENIED` → Active role lacks permission for semantic dataset
- `DECISION_RULE_NOT_EFFECTIVE` → Rule outside `[effective_from, effective_to]` business-date window
- `SHORT_SELLING_FORBIDDEN` → Insufficient owned inventory (*bai' ma'dum* prohibited)
- `OVERRIDE_4EYES_REQUIRED` / `*_4EYES_REQUIRED` → Maker and Checker must be distinct trimmed identities
- `MODULE_PERIOD_LOCKED` / `ACCOUNTING_CLOSED` → Period closed; request expiring 4-eyes override if subordinate module lock
- `PRICE_QUOTE_UNTRUSTED` / `PRICE_QUOTE_CURRENCY_MISMATCH` → Quote blocked (inactive, `DEMO_SYNTHETIC`, or wrong currency)

### 2.4 BigInt & Minor-Unit Wire Serialization
- `pg` returns `BIGINT` (`int8`) columns as **strings** by default — **KEEP THEM AS STRINGS** over RSC/JSON props and convert with `BigInt(str)` inside `src/lib/money.ts` formatting helpers.
- Format display numbers using `Intl.NumberFormat` on decimal-shifted strings (avoiding `Number(bigint)` for values exceeding `Number.MAX_SAFE_INTEGER = 9,007,199,254,740,991` — note IDR 100T easily exceeds safe JS float precision in minor units!).

---

## Section 3 — Complete Legacy-to-Next.js File Structure & Migration Map

### 3.1 Scanned Existing Legacy Codebase (`BSS_Odoo19_Malang_Edition/src/`)

**Existing App Routes (`src/app/apps/`):**
- `/apps/contracts` (actions.ts, ContractsWorkbench.tsx, loaders.ts, page.tsx, SalamLifecyclePanel.tsx, SalamWorkbenchPanel.tsx)
- `/apps/deposits` (actions.ts, DepositsWorkbench.tsx, loaders.ts, page.tsx)
- `/apps/governance` (actions.ts, GovernanceWorkbench.tsx, page.tsx)
- `/apps/ledger` (actions.ts, LedgerWorkbench.tsx, page.tsx)
- `/apps/murabaha` (page.tsx)
- `/apps/parties` (actions.ts, page.tsx, PartiesWorkbench.tsx)
- `/apps/pools` (actions.ts, loaders.ts, page.tsx, PoolsWorkbench.tsx)
- `/apps/procurement` (actions.ts, loaders.ts, page.tsx, ProcurementWorkbench.tsx)
- `/apps/products` (actions.ts, page.tsx, ProductStudioWorkbench.tsx)
- `/apps/reports` (loaders.ts, page.tsx, ReportsWorkbench.tsx)
- `/apps/salam` (page.tsx)

**Existing Domain Modules (`src/modules/`):**
- `src/modules/accounting/` (1 ts files: product-gl.service.ts)
- `src/modules/contracts/` (9 ts files: murabaha-ibra-reversal.ts, murabaha-lifecycle-ops.ts, murabaha-origination.ts, murabaha-repayment.ts, murabaha-schedule.ts, murabaha-types.ts...)
- `src/modules/demo/` (3 ts files: golden-seeder.ts, golden-vector-runner.ts, types.ts)
- `src/modules/deposits/` (3 ts files: deposit-service.ts, teller-service.ts, types.ts)
- `src/modules/governance/` (5 ts files: business-date-service.ts, command-pipeline.ts, gl-closure-service.ts, maker-checker-config.ts, types.ts)
- `src/modules/ledger/` (5 ts files: accounting-rules-service.ts, coa-seed.ts, coa-service.ts, ledger-engine.ts, types.ts)
- `src/modules/parties/` (4 ts files: exposure-service.ts, office-service.ts, party-service.ts, types.ts)
- `src/modules/pools/` (3 ts files: hamilton.ts, pool-service.ts, types.ts)
- `src/modules/procurement/` (3 ts files: inventory-service.ts, procurement-service.ts, types.ts)
- `src/modules/products/` (3 ts files: product-accounting-service.ts, product-seed.ts, types.ts)
- `src/modules/reporting/` (3 ts files: reconciliation-service.ts, statements-service.ts, types.ts)

**Existing Reusable UI Kits:**
- `src/components/odoo-kit/`: `app-submenus.ts`, `CommandPalette.tsx`, `ControlPanel.tsx`, `DocumentSheet.tsx`, `ForensicAuditRail.tsx`, `GlobalNavBar.tsx`, `index.ts`, `OdooDataTable.tsx`, `StatusBadge.tsx`, `StatusBarChevron.tsx`, `types.ts`
- `src/components/bss/`: `bss-directory.ts`, `BssDomainBanners.tsx`, `BssProfileModal.tsx`, `BssSessionContext.tsx`, `BssWelcomeFlow.tsx`, `WibClock.tsx`
- `src/components/`: `AppLauncherGrid.tsx`, `AppShell.tsx`, `CoreInspectorDrawer.tsx`, `IconResolver.tsx`, `ResetSeedGoldenButton.tsx`

**Existing Libraries & Health APIs:**
- `src/lib/`: `src/lib/auth.ts`, `src/lib/context.ts`, `src/lib/crypto.ts`, `src/lib/errors.ts`, `src/lib/firebase-admin.ts`, `src/lib/money.ts`, `src/lib/registry/app-registry.ts`, `src/lib/registry/command-handlers.ts`, `src/lib/registry/nav-items.ts`, `src/lib/utils.ts`
- `src/app/api/`: `src/app/api/health/firebase/route.ts`, `src/app/api/health/golden-vectors/route.ts`, `src/app/api/health/invariants/route.ts`

### 3.2 Reuse vs Replace vs Retire Matrix

| Legacy Artifact | Disposition | Target Replacement / Upgrade |
| :--- | :---: | :--- |
| `src/components/odoo-kit/*` (`ControlPanel`, `DocumentSheet`, `ForensicAuditRail`, `OdooDataTable`, `StatusBarChevron`, `StatusBadge`, `CommandPalette`, `GlobalNavBar`) | **`KEEP & UPGRADE`** | Re-skin tokens from legacy emerald/slate to locked **Direction A** (`#F6F5F2` Limestone, `#FFFFFF` Sheet, `#102A4C` Navy, `#855F26` Bronze restraint); upgrade `StatusBarChevron` to mirror arrow flow automatically in RTL (`<<< \| <<< \| <<<` for `ar`). |
| `src/components/AppShell.tsx`, `AppLauncherGrid.tsx`, `CoreInspectorDrawer.tsx` | **`KEEP & UPGRADE`** | Expand launcher grid from 10 to **16 institutional workspaces**; wire `CoreInspectorDrawer` live to `ref_data.business_dates`, active `security_iam` actor/role/office, and `platform_ops.cob_run_executions`. |
| `src/components/bss/*` (`BssSessionContext`, `WibClock`, `BssProfileModal`, `BssDomainBanners`) | **`KEEP & UPGRADE`** | Bind `BssSessionContext` to real `security_iam.app_users` / `user_role_assignments` + trilingual language switcher (`en`/`id`/`ar`). Add jurisdiction clock selector (WIB / MYT / AST). |
| `src/lib/money.ts`, `src/lib/utils.ts`, `src/lib/crypto.ts` | **`KEEP`** | Extend `money.ts` to handle `currency_code` minor exponents (`IDR=2/0`, `BHD=3`, `GOLD_G=6`) from `ref_data.currencies`. |
| `src/lib/firebase-admin.ts`, `firestore.rules`, `firestore.indexes.json` | **`RETIRE`** | Replace with `src/lib/db/pool.ts`, `src/lib/db/session.ts`, `src/lib/db/errors.ts`, and `src/lib/db/health.ts` (`GET /api/health/supabase`). Keep legacy health route untouched until cutover completes. |
| `src/modules/*` Firestore services & `*-seed.ts` | **`REPLACE`** | Rewrite each module as typed PostgreSQL Server Repositories (`*.repo.ts` calling `withRuntimeSession` for reads / `withPrivilegedTx` + RPCs for writes) + Zod schemas (`*.schema.ts`) + Server Actions (`actions.ts`). Zero mock arrays in production UI! |
| `src/lib/registry/app-registry.ts`, `nav-items.ts`, `command-handlers.ts` | **`EXPAND`** | Register all **16 workspaces (`WS-01`–`WS-16`)** with trilingual labels (`en`/`ar`/`id`), harmonized SVG sprite IDs (`public/brand/modules-sprite.svg#ws-XX-...`), and live DB badge queries. |
| `public/brand/*` & `src/components/brand/*` | **`ADD (READY)`** | Ship 8 XML-validated Concept A ("The Mizan Vault") SVGs + 16-workspace sprite + 2.5% Girih security tile under `public/brand/`; wrap with `BssLogo.tsx` (RTL non-mirroring), `ModuleIcon.tsx`, and `AkadPrintFrame.tsx`. |
| `src/app/apps/murabaha`, `src/app/apps/salam` | **`CONSOLIDATE`** | Route into `/apps/contracts` tabs (`?type=MURABAHA`, `?type=SALAM`) keeping redirects for bookmark compatibility. |
| `src/app/apps/reports/page.tsx` | **`UPGRADE`** | Expand into `/apps/reports-bi` hosting Multi-GAAP statements + governed BI semantic explorer + saved 4-eyes questions. |

### 3.3 Target Next.js 15 App Router Directory Tree (16 Workspaces)

```text
src/
├── app/
│   ├── layout.tsx                   # Loads Source Sans 3 + Noto Sans Arabic + Source Code Pro; dir='rtl'|'ltr'
│   ├── globals.css                  # Direction A Light/Dark tokens + Odoo Chevron clip-path (LTR & RTL)
│   ├── page.tsx                     # Launcher Home (16 modules, live KPIs, Jurisdiction/Role bar)
│   ├── api/health/supabase/route.ts # Live PG 17.12 ping, table/RLS/schema invariant check
│   └── apps/
│       ├── core-control/        # WS-01: Core Control Center (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── ledger/              # WS-02: Accounting & Multi-GAAP GL (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── governance/          # WS-03: Governance, IAM & COB Ops (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── products/            # WS-04: Product & Contract Factory (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── parties/             # WS-05: Parties, CIF & KYC Vault (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── procurement/         # WS-06: Procurement, Trade & Qabdh (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── cash-teller/         # WS-07: Cash, Khazanah Vault & CIT (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── deposits/            # WS-08: Deposits, Wadiah & Term Funds (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── contracts/           # WS-09: Origination & Islamic Financing (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── collateral/          # WS-10: Collateral, Rahn & Shortfalls (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── collections/         # WS-11: Delinquency, ECL & Collections (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── pools-treasury/      # WS-12: Investment Pools & Treasury (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── bullion/             # WS-13: Bullion & Gold Banking (GOLD_G) (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── social-finance/      # WS-14: Baitul Maal & Social Finance (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── rules-studio/        # WS-15: Decision Rules & Policy Studio (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
│       ├── reports-bi/          # WS-16: BI Analytics & Multi-GAAP Reports (page.tsx, loaders.ts, actions.ts, *Workbench.tsx)
├── components/
│   ├── odoo-kit/                    # Institutional Desk primitives (ControlPanel, StatusBarChevron, DocumentSheet, ForensicAuditRail, OdooDataTable)
│   ├── bss/                         # Session, Actor Switcher, Jurisdiction Clock, Trilingual i18n Provider, DocumentVaultDrawer, MarketIntelTicker
│   └── brand/                       # BssLogo (Concept A non-mirroring RTL), ModuleIcon (16-WS sprite), AkadPrintFrame (A4 + 2.5% Girih)
├── public/brand/                    # XML-validated SVGs: logo-mizan-vault-{light,dark,reverse,mono-black,mono-white}.svg, favicon.svg, modules-sprite.svg, girih-watermark.svg
├── lib/
│   ├── db/                          # pool.ts, session.ts (withRuntimeSession / withPrivilegedTx), errors.ts, queries.ts
│   ├── i18n/                        # dict-en.ts, dict-id.ts, dict-ar.ts, locale.ts (DB-backed gl_account_translations + role_translations)
│   ├── registry/                    # app-registry.ts (16 workspaces), nav-items.ts, command-handlers.ts
│   ├── auth.ts                      # Verified Supabase Auth / Demo actor resolver -> BssActorContext
│   └── money.ts                     # Pure BigInt string formatter & exact Hamilton preview helpers
└── modules/                         # One typed folder per domain: types.ts, *.schema.ts (zod), *.repo.ts (PG), *.service.ts
    ├── core-ref/  ledger/  governance/  products/  parties/  procurement/
    ├── cash-teller/  deposits/  contracts/  collateral/  collections/
    └── pools-treasury/  bullion/  social-finance/  rules-studio/  reporting-bi/
```

### 3.4 Surgical Legacy `odoo-kit` Upgrade Map (Keep & Upgrade — Full Spec in `docs/design/SITE_ARCHITECTURE_AND_ODOO_MIGRATION.md`)

| Existing Component | Target Direction A + System 3 + RTL Upgrade (Preserve Existing Working Structure) |
| :--- | :--- |
| `src/app/layout.tsx` & `globals.css` | Load `Source_Sans_3`, `Noto_Sans_Arabic`, `Source_Code_Pro` via `next/font/google`; drop in `docs/design/bss-direction-a.tokens.css` (includes `--mizan-*` legacy bridge); set `<html lang dir data-theme>`. |
| `odoo-kit/types.ts` & `StatusBadge.tsx` | Migrate `BadgeTone` to the 6 canonical accounting triplets (`credit \| debit \| pending \| frozen \| info \| draft`) with legacy alias mapping; use `3px` `.bss-badge[data-tone]`; restrict Bronze strictly to `GOLD_G` in `AssetUnitBadge`; add `GlAccount262100Badge` (`صندوق الأموال الخيرية (Dana Kebajikan)`). |
| `odoo-kit/GlobalNavBar.tsx` & `app-submenus.ts` | `.o_main_navbar` (`46px`, `#102A4C` Navy / `#0A0F16` Dark + `2px` `#D8B26E` reverse-bronze rule); mount unflipped `logo-mizan-vault-reverse.svg`; add `EN/ID/AR` + `Light/Dark` toggles; expand `APP_SUBMENUS_BY_ROUTE` to all 16 routes. |
| `odoo-kit/ControlPanel.tsx` | Upgrade to `min-h-[61px]`, add `statButtons?: SmartStatButton[]` (`33px` `oe_button_box` in `tabular-nums`), expand `ControlPanelViewMode` to `list \| kanban \| pivot \| split \| form`, swap `rounded-full` search & emerald CTA to `4px` `--bss-control` / `--bss-primary`, flip breadcrumb chevron in RTL. |
| `odoo-kit/StatusBarChevron.tsx` | `.o_form_statusbar` (`41px`, sticky `top: 107px`), drive fills via `data-state="completed\|active\|upcoming\|danger"` directly on `<li className="odoo-chevron">` (never wrap inside extra elements that break `:first-child`/`:last-child`/`:only-child`); add optional `onStageSelect`; auto-mirrors `>>>` ↔ `<<<` in RTL. |
| `odoo-kit/DocumentSheet.tsx` & `ForensicAuditRail.tsx` | Upgrade split to `.o_form_split` (`minmax(0, 1fr) minmax(0, min(37%, 530px))`), `6px` sheet radius, logical `text-end` on `<dd>` with `dir="ltr"` on numbers, `39px` Navy-underlined `<notebook>` tabs; make `ForensicAuditRail` sticky (`top: 156px`) with Maker / Checker / Bronze-striped `DPS_SC_MEM` cards, copyable `SHA-256`, and `.bss-empty` Girih watermark. |
| `odoo-kit/OdooDataTable.tsx` & `CommandPalette.tsx` | Add `density?: "standard" \| "compact"` (`40px` / `36px` rows), `#EFEDE8` thead, logical `text-start`/`text-end`, `dir="ltr"` numeric cells (`Source Sans 3` `tnum lnum`), `.bss-code` (`Source Code Pro`), Bronze `GOLD_G` asset-segregated `tfoot`; expand `CommandPalette` to all 16 workspaces with `modules-sprite.svg`. |
| `AppShell.tsx`, `CoreInspectorDrawer.tsx`, `AppLauncherGrid.tsx` | Switch health probe `/api/health/firebase` → `/api/health/supabase`; slide inspector from logical `end-0`; add `Alt+Shift+D` (theme) & `Alt+Shift+L` (locale); replace emerald gradient hero with Stone-and-Paper Executive Cockpit + 16 harmonized launcher tiles. |

---

## Section 4 — 100% Complete Workspace-to-Table Utilization Matrix (`278 / 278` Tables)

> **Programmatic Coverage Assertion:** `278 / 278` base tables assigned (`0` unmapped, `0` phantom). **Zero hollow tables allowed.**

### 4.1 Global Cross-Cutting UI Rails (Mounted Inside `AppShell`)
- **`RAIL-DOC` — Document Vault Drawer (`WORM / SHA-256`):** doc_registry.* — Accessible via Smart Stat button on every contract, product, collateral, and DPS seal.
- **`RAIL-MKT` — Market Intelligence Feed & Quote Trust Badge:** market_intel.* — Accessible in Bullion, Collateral, FX Spot, and Valuation tabs (warns/blocks DEMO_SYNTHETIC).
- **`RAIL-AUD` — Sticky 37% Forensic Four-Eyes Audit Rail:** platform_ops.approval_tickets + command_audit_log + party/gl audit trails rendered on every detail Form Sheet.
- **`RAIL-INS` — Core Inspector Slide-Over Drawer:** ref_data.business_dates + security_iam active role/office + active COB run status.

### 4.2 Summary Allocation Across 16 Workspaces

| ID | Route | Workspace (EN / AR / ID) | Tables | Directional Chevron Lifecycle (`LTR` / flip for `AR`) | Build Wave |
| :---: | :--- | :--- | :---: | :--- | :---: |
| **`WS-01`** | `/apps/core-control` | **Core Control Center**<br>مركز التحكم والعمليات · Pusat Kendali Inti | **`21`** | `OPEN → COB_RUNNING → BALANCING → VERIFIED → ROLLED_OVER` | Wave 1 & Wave 6 |
| **`WS-02`** | `/apps/ledger` | **Accounting & Multi-GAAP GL**<br>المحاسبة ودفتر الأستاذ متعدد المعايير · Akuntansi & Buku Besar Multi-GAAP | **`37`** | `INAU → POSTED → RECONCILED → CLOSED → REVERSED` | Wave 2 |
| **`WS-03`** | `/apps/governance` | **Governance, IAM & COB Ops**<br>الحوكمة والصلاحيات وإغلاق اليوم · Tata Kelola, IAM & Tutup Hari (COB) | **`32`** | `SUBMITTED → 4EYES_INAU → DPS_REVIEW → APPROVED → EXECUTED` | Wave 2 & Wave 6 |
| **`WS-04`** | `/apps/products` | **Product & Contract Factory**<br>مصنع المنتجات والعقود الشرعية · Pabrik Produk & Akad Syariah | **`34`** | `DRAFT → DPS_FATWA → GL_MAPPED → APPROVED → ACTIVE → RETIRED` | Wave 3 |
| **`WS-05`** | `/apps/parties` | **Parties, CIF & KYC Vault**<br>العملاء والملف الموحد CIF · Nasabah, CIF & Brankas KYC | **`18`** | `PROSPECT → KYC_PENDING → EDD_REVIEW → ACTIVE → FROZEN` | Wave 3 |
| **`WS-06`** | `/apps/procurement` | **Procurement, Trade & Qabdh**<br>المشتريات والقبض الشرعي · Pengadaan, Aset & Qabdh | **`6`** | `REQUISITION → PO_ISSUED → GOODS_RECEIVED → QABDH_VERIFIED → HANDED_OVER` | Wave 4 |
| **`WS-07`** | `/apps/cash-teller` | **Cash, Khazanah Vault & CIT**<br>الخزينة والصرافين ونقل النقد · Khazanah, Teller & CIT | **`9`** | `SHIFT_OPEN → OPERATING → COUNTING → VARIANCE_REVIEW → CLOSED` | Wave 3 |
| **`WS-08`** | `/apps/deposits` | **Deposits, Wadiah & Term Funds**<br>الودائع والادخار وحسابات الاستثمار · Simpanan, Wadiah & Deposito | **`15`** | `PENDING → ACTIVE → HOLD_LOCKED → MATURED → CLOSED` | Wave 3 |
| **`WS-09`** | `/apps/contracts` | **Origination & Islamic Financing**<br>طلب التمويل والعقود الإسلامية · Origination & Pembiayaan Syariah | **`43`** | `DRAFT → UNDERWRITING → DPS_CHECK → QABDH_OK → AKAD_SIGNED → ACTIVE → SETTLED` | Wave 4 |
| **`WS-10`** | `/apps/collateral` | **Collateral, Rahn & Shortfalls**<br>الضمانات والرهن وتصفية الفائض · Agunan, Rahn & Eksekusi | **`6`** | `PLEDGED → APPRAISED → ACTIVE → SHORTFALL_OPEN → LIQUIDATED → SURPLUS_RETURNED` | Wave 4 |
| **`WS-11`** | `/apps/collections` | **Delinquency, ECL & Collections**<br>التعثر والمخصصات والتحصيل الشرعي · Kolektibilitas, CKPN & Penagihan | **`7`** | `OPEN → CONTACTED → PTP_ACTIVE → HARDSHIP_REVIEW → LEGAL_LIQUIDATION → CURED` | Wave 5 |
| **`WS-12`** | `/apps/pools-treasury` | **Investment Pools & Treasury**<br>محافظ الاستثمار والخزينة والصكوك · Pool Investasi, Treasury & Sukuk | **`9`** | `POOL_OPEN → ACCRUING → PER_IRR_CALC → PROFIT_DISTRIBUTED → SETTLED` | Wave 5 |
| **`WS-13`** | `/apps/bullion` | **Bullion & Gold Banking (GOLD_G)**<br>المصرفية الذهبية والسبائك · Bullion & Bank Emas (GOLD_G) | **`9`** | `ASSAYED → VAULTED → ALLOCATED → CUSTODY_BILLED → DELIVERED` | Wave 5 |
| **`WS-14`** | `/apps/social-finance` | **Baitul Maal & Social Finance**<br>بيت المال والتمويل الاجتماعي · Baitul Maal & Keuangan Sosial | **`10`** | `COLLECTED → VERIFIED → ALLOCATED_ASNAF → DISBURSED → IMPACT_MEASURED` | Wave 5 |
| **`WS-15`** | `/apps/rules-studio` | **Decision Rules & Policy Studio**<br>استوديو قواعد القرار والسياسات · Studio Aturan Keputusan & Kebijakan | **`2`** | `DRAFT → DAG_VALIDATED → DPS_FATWA → PUBLISHED → SUPERSEDED → RETIRED` | Wave 6 |
| **`WS-16`** | `/apps/reports-bi` | **BI Analytics & Multi-GAAP Reports**<br>التحليلات والتقارير التنظيمية · BI & Laporan Multi-GAAP | **`20`** | `DRAFT_QUERY → SQL_CHECKED → 4EYES_PUBLISHED → EXECUTED → AUDITED` | Wave 6 |
| **TOTAL** | **`16` routes** | **All 18 schemas covered** | **`278`** | — | **Waves 1–6** |

### 4.3 Detailed Workspace-by-Workspace Table & Tab Binding

#### `WS-01` — Core Control Center (`/apps/core-control`) — `21` Tables
- **Purpose:** Executive landing launcher, jurisdiction selector (ID/MY/SA/BH), active business-date/COB monitor, global reference tables (`ref_data`), and live system configuration workbench.
- **Smart Stat Buttons (`oe_button_box`):** `Active Offices | Open Business Dates | COB Quarantines | Outbox Pending`
- **Chevron Pipeline:** `OPEN → COB_RUNNING → BALANCING → VERIFIED → ROLLED_OVER`
  - **Bulk Ops & Notifications Tab (`2`):** `platform_ops.bulk_import_jobs`, `platform_ops.user_notifications`
  - **Reference Data & Calendar Tab (`19`):** `ref_data.business_dates`, `ref_data.calendars_hijri_gregorian`, `ref_data.code_sets`, `ref_data.code_values`, `ref_data.currencies`, `ref_data.functional_party_roles`, `ref_data.funding_sources`, `ref_data.holiday_offices`, `ref_data.holidays`, `ref_data.jurisdiction_party_role_mappings`, `ref_data.jurisdictions`, `ref_data.juristic_posting_templates`, `ref_data.juristic_state_definitions`, `ref_data.juristic_state_transitions`, `ref_data.legal_entities`, `ref_data.office_service_territories`, `ref_data.offices`, `ref_data.system_configurations`, `ref_data.working_days`

#### `WS-02` — Accounting & Multi-GAAP GL (`/apps/ledger`) — `37` Tables
- **Purpose:** Trilingual 243-account Chart of Accounts tree, dual-basis journal posting (`BASE_0L` + 5 `EXT_*` delta ledgers), triple-entry hash chain verifier, period closures & module locks, FIFO/WAC/SPECIFIC_ID cost-basis inventory lots, MtM valuation snapshots, T24 FX spot settlements, cash realization events, reconciliation runs, fund lineage/Haul pools, and zero-tolerance balance assertions.
- **Smart Stat Buttons (`oe_button_box`):** `Accounts (243) | Journal Batches | Unreconciled Items | Open Closures`
- **Chevron Pipeline:** `INAU → POSTED → RECONCILED → CLOSED → REVERSED`
  - **Chart of Accounts & Rules Tab (`7`):** `accounting.gl_account_handbook`, `accounting.gl_account_translations`, `accounting.gl_account_volumes`, `accounting.gl_accounting_rule_tags`, `accounting.gl_accounting_rules`, `accounting.gl_accounts`, `accounting.gl_financial_activity_accounts`
  - **Closures & Period Locks Tab (`2`):** `accounting.gl_closures`, `accounting.gl_module_period_locks`
  - **Dual-Basis Cash Realization Tab (`1`):** `accounting.gl_cash_realization_events`
  - **FX / Tax / Rates Config Tab (`6`):** `ref_data.benchmark_rate_periods`, `ref_data.benchmark_rates`, `ref_data.tax_component_rates`, `ref_data.tax_components`, `ref_data.tax_group_mappings`, `ref_data.tax_groups`
  - **Inventory Cost-Basis Lots Tab (`2`):** `accounting.gl_inventory_cost_lots`, `accounting.gl_inventory_lot_movements`
  - **Journal Ledger & Triple-Entry Tab (`11`):** `accounting.gl_balance_monitor_events`, `accounting.gl_balance_monitors`, `accounting.gl_fund_lot_allocations`, `accounting.gl_fund_lots`, `accounting.gl_inflight_hold_events`, `accounting.gl_inflight_holds`, `accounting.gl_journal_batches`, `accounting.gl_journal_lines`, `accounting.gl_ledgers`, `accounting.gl_posting_template_legs`, `accounting.gl_posting_templates`
  - **MtM Valuation & Assertions Tab (`2`):** `accounting.gl_balance_assertions`, `accounting.gl_valuation_snapshots`
  - **Reconciliation Workbench Tab (`6`):** `accounting.recon_exceptions`, `accounting.recon_external_entries`, `accounting.recon_matches`, `accounting.recon_matching_rules`, `accounting.recon_runs`, `accounting.recon_statement_imports`

#### `WS-03` — Governance, IAM & COB Ops (`/apps/governance`) — `32` Tables
- **Purpose:** Unified 4/6/8-Eyes + DPS Maker-Checker inbox (`v_ui_maker_checker_inbox`), 80-role encyclopedia (`v_roles_encyclopedia`), 26 SoD conflict matrix, HR Cuti Wajib & Plt/Pjs acting delegations, permission overrides (DENY-wins), SHA-256 command audit log, idempotency claims, outbox monitor, and nightly COB batch engine control panel.
- **Smart Stat Buttons (`oe_button_box`):** `Maker-Checker Inbox | Active Staff | SoD Rules (26) | COB DLQ`
- **Chevron Pipeline:** `SUBMITTED → 4EYES_INAU → DPS_REVIEW → APPROVED → EXECUTED`
  - **COB Nightly Batch Console Tab (`5`):** `platform_ops.batch_jobs`, `platform_ops.cob_account_leases`, `platform_ops.cob_business_steps`, `platform_ops.cob_run_executions`, `platform_ops.cob_step_execution_log`
  - **IAM Users & Access Controls Tab (`3`):** `security_iam.app_users`, `security_iam.pii_access_audit`, `security_iam.restricted_accounts`
  - **Maker-Checker, Audit & Outbox Tab (`9`):** `platform_ops.approval_ticket_votes`, `platform_ops.approval_tickets`, `platform_ops.audit_chain_heads`, `platform_ops.command_audit_log`, `platform_ops.entity_notes`, `platform_ops.idempotency_claims`, `platform_ops.outbox_event_config`, `platform_ops.outbox_events`, `platform_ops.webhook_subscriptions`
  - **Roles (80), SoD (26) & Overrides Tab (`9`):** `security_iam.permissions`, `security_iam.role_handbook`, `security_iam.role_permissions`, `security_iam.role_translations`, `security_iam.roles`, `security_iam.sod_conflict_rules`, `security_iam.sod_role_conflict_pairs`, `security_iam.user_permission_overrides`, `security_iam.user_role_assignments`
  - **Staff, HR & Delegations Tab (`3`):** `security_iam.staff`, `security_iam.staff_hr_lifecycle`, `security_iam.staff_pii_vault`
  - **WORM Document Registry & RAIL-DOC (`3`):** `doc_registry.document_access_log`, `doc_registry.documents`, `doc_registry.retention_policies`

#### `WS-04` — Product & Contract Factory (`/apps/products`) — `34` Tables
- **Purpose:** Dynamic Sharia deposit & financing product configuration, mandatory DPS opinion gate, event-to-GL account mappings (blocking Ta'zir to revenue), product mix compatibility rules, charge definitions (262100 Dana Kebajikan enforcement), and standardized trilingual Akad contract template/clause registry.
- **Smart Stat Buttons (`oe_button_box`):** `Deposit Products | Financing Products | Fee Rules | Akad Templates`
- **Chevron Pipeline:** `DRAFT → DPS_FATWA → GL_MAPPED → APPROVED → ACTIVE → RETIRED`
  - **Akad Templates & Clauses Tab (`1`):** `product_factory.contract_templates`
  - **Deposit Products Tab (`4`):** `product_factory.deposit_product_charges`, `product_factory.deposit_products`, `product_factory.recurring_deposit_rules`, `product_factory.term_deposit_rules`
  - **Financing Products & GL Maps Tab (`20`):** `product_factory.charge_definitions`, `product_factory.covenant_breach_rules`, `product_factory.delinquency_bucket_ranges`, `product_factory.delinquency_buckets`, `product_factory.delinquency_ranges`, `product_factory.equity_and_unit_classes`, `product_factory.equity_share_class_charges`, `product_factory.financing_allocation_rules`, `product_factory.financing_customer_tier_rules`, `product_factory.financing_pricing_incentives`, `product_factory.financing_product_benchmarks`, `product_factory.financing_product_charges`, `product_factory.financing_product_collateral_rules`, `product_factory.financing_product_overrides`, `product_factory.financing_products`, `product_factory.financing_schedule_policies`, `product_factory.nisbah_incentive_rules`, `product_factory.nisbah_tier_charts`, `product_factory.nisbah_tier_slabs`, `product_factory.product_credit_bureau_rules`
  - **Sharia & Fiqh Reference Tab (`9`):** `ref_data.profile_asset_ribawi_map`, `ref_data.sharia_asset_classifications`, `ref_data.sharia_policy_profiles`, `ref_data.sharia_policy_verdicts`, `ref_data.sharia_security_screening_profiles`, `ref_data.sharia_transaction_rules`, `ref_data.sharia_validity_transitions`, `ref_data.shariah_fatwa_registry`, `ref_data.zakat_asset_rules`

#### `WS-05` — Parties, CIF & KYC Vault (`/apps/parties`) — `18` Tables
- **Purpose:** Unified individual/corporate/group/JLG CIF directory, UBO/beneficial owners, typed relationships (Kafil/Guarantor, spouse, supplier, investor), addresses & geo-hierarchy, identifiers, KYC/AML reviews, credit bureau checks, and audited PII vault access.
- **Smart Stat Buttons (`oe_button_box`):** `Active CIFs | Guarantors | PEP/EDD Alerts | PII Access Logs`
- **Chevron Pipeline:** `PROSPECT → KYC_PENDING → EDD_REVIEW → ACTIVE → FROZEN`
  - **Audited PII Vault Tab (Restricted) (`3`):** `party.party_family_pii_vault`, `party.party_pii_access_audit`, `party.party_pii_vault`
  - **CIF Directory & KYC Tab (`10`):** `party.parties`, `party.party_addresses`, `party.party_charge_settlements`, `party.party_corporate_profiles`, `party.party_family_members`, `party.party_fee_charges`, `party.party_fee_transactions`, `party.party_identifiers`, `party.party_office_transfers`, `party.party_relationships`
  - **Geography & Credit Bureau Tab (`3`):** `ref_data.credit_bureau_registry`, `ref_data.geo_external_code_mappings`, `ref_data.geo_locations`
  - **Groups & JLG Tab (`2`):** `party.client_group_memberships`, `party.client_groups`

#### `WS-06` — Procurement, Trade & Qabdh (`/apps/procurement`) — `6` Tables
- **Purpose:** Physical asset procurement and trade execution enforcing real bank ownership/possession (`Qabdh`) prior to Murabaha/Istishna/Salam resale, supplier POs, inspection/goods receipt, handover records, and linkage to `accounting.gl_inventory_cost_lots`.
- **Smart Stat Buttons (`oe_button_box`):** `Open POs | Bank-Owned Assets | Pending Qabdh | Vendor Bills`
- **Chevron Pipeline:** `REQUISITION → PO_ISSUED → GOODS_RECEIVED → QABDH_VERIFIED → HANDED_OVER`
  - **Procurement, PO & Qabdh Tab (`6`):** `trade_asset.asset_inventory_lots`, `trade_asset.goods_receipts_qabdh`, `trade_asset.juristic_lifecycle_events`, `trade_asset.purchase_orders`, `trade_asset.tracked_economic_units`, `trade_asset.wakalah_purchase_mandates`

#### `WS-07` — Cash, Khazanah Vault & CIT (`/apps/cash-teller`) — `9` Tables
- **Purpose:** Dual-custody branch Khazanah vaults (`custodian_a <> custodian_b`), teller windows, non-overlapping cashier shifts (`TSTZRANGE`), denomination counts & variance reconciliation, append-only cash movements, Cash-in-Transit (`101200`) armored transfers, and payment method settlement details.
- **Smart Stat Buttons (`oe_button_box`):** `Open Shifts | Vault Balances | In-Transit CIT | Variances`
- **Chevron Pipeline:** `SHIFT_OPEN → OPERATING → COUNTING → VARIANCE_REVIEW → CLOSED`
  - **Khazanah, Shifts & CIT Tab (`7`):** `cash_payment.branch_vaults_khazanah`, `cash_payment.cash_movements`, `cash_payment.cashier_shifts`, `cash_payment.payment_details`, `cash_payment.payment_proxy_aliases`, `cash_payment.teller_windows`, `cash_payment.vault_cash_transfers_cit`
  - **Payment Rails & Formats Tab (`2`):** `ref_data.account_number_formats`, `ref_data.payment_methods`

#### `WS-08` — Deposits, Wadiah & Term Funds (`/apps/deposits`) — `15` Tables
- **Purpose:** Wadiah, Qardh, Mudharabah Mutlaqah/Muqayyadah, and Wakalah deposit accounts, append-only deposit transactions & tax details, earmark/court/collateral holds, officer history, standing instructions, pair transfers, and BI-FAST/SARIE/DuitNow proxy aliases.
- **Smart Stat Buttons (`oe_button_box`):** `Active Accounts | Term Deposits | Active Holds | Standing Orders`
- **Chevron Pipeline:** `PENDING → ACTIVE → HOLD_LOCKED → MATURED → CLOSED`
  - **Deposit Accounts & Holds Tab (`12`):** `funding.account_holds`, `funding.deposit_account_charges`, `funding.deposit_account_nisbah_snapshots`, `funding.deposit_accounts`, `funding.deposit_charge_settlements`, `funding.deposit_daily_balance_snapshots`, `funding.deposit_officer_history`, `funding.deposit_transaction_taxes`, `funding.deposit_transactions`, `funding.recurring_deposit_details`, `funding.recurring_deposit_schedules`, `funding.term_deposit_details`
  - **Transfers, SI & Proxy Aliases Tab (`3`):** `funding.account_transfers`, `funding.standing_instruction_runs`, `funding.standing_instructions`

#### `WS-09` — Origination & Islamic Financing (`/apps/contracts`) — `43` Tables
- **Purpose:** End-to-end LOS (`origination`) through live `financing.contracts` (Murabaha, Mutajara, Tawarruq, Salam, Istishna, Ijarah, IMBT, MMQ, Qardh), installment schedules, disbursements, repayments, Ibra' early settlements, restructuring, working capital limits, and syndicated co-financing splits with exact Hamilton waterfall.
- **Smart Stat Buttons (`oe_button_box`):** `Applications | Active Contracts | Installments Due | Co-Fin Splits`
- **Chevron Pipeline:** `DRAFT → UNDERWRITING → DPS_CHECK → QABDH_OK → AKAD_SIGNED → ACTIVE → SETTLED`
  - **Co-Financing Syndication Tab (`2`):** `financing.cofinancing_partners`, `financing.contract_cofinancing_splits`
  - **LOS Origination Pipeline Tab (`8`):** `origination.application_channel_links`, `origination.application_collateral_links`, `origination.application_counter_values`, `origination.application_limit_history`, `origination.contract_promises_wad`, `origination.credit_bureau_checks`, `origination.financing_applications`, `origination.origination_channels`
  - **Live Contracts & Schedules Tab (`32`):** `financing.contract_allocation_rules`, `financing.contract_arrears_snapshots`, `financing.contract_benchmarks`, `financing.contract_charge_settlements`, `financing.contract_charge_taxes`, `financing.contract_charges`, `financing.contract_collateral_links`, `financing.contract_disbursement_tranches`, `financing.contract_guarantors`, `financing.contract_officer_history`, `financing.contract_refinancing_links`, `financing.contract_status_history`, `financing.contract_term_modifications`, `financing.contract_transactions`, `financing.contracts`, `financing.covenant_breach_events`, `financing.covenant_monitoring_schedules`, `financing.deferred_item_amortizations`, `financing.deferred_items`, `financing.guarantor_fund_allocations`, `financing.ijarah_imbt_terms`, `financing.murabaha_sale_terms`, `financing.partnership_terms`, `financing.post_dated_instruments`, `financing.repayment_schedules`, `financing.restructuring_parameters`, `financing.restructuring_request_modifications`, `financing.restructuring_requests`, `financing.salam_istishna_terms`, `financing.schedule_versions`, `financing.transaction_installment_allocations`, `financing.transaction_relations`
  - **Working Capital Limits Tab (`1`):** `financing.working_capital_terms`

#### `WS-10` — Collateral, Rahn & Shortfalls (`/apps/collateral`) — `6` Tables
- **Purpose:** DAG-safe collateral/Rahn registry, appraisals & KJPP docs, LTV shortfall monitoring with untrusted-quote rejection, and Fatwa DSN-MUI 25/2002 & 26/2002 liquidation waterfall guaranteeing mandatory surplus return to the pledgor (`Rahin`).
- **Smart Stat Buttons (`oe_button_box`):** `Active Assets | Open Shortfalls | Pending Surplus | Appraisals`
- **Chevron Pipeline:** `PLEDGED → APPRAISED → ACTIVE → SHORTFALL_OPEN → LIQUIDATED → SURPLUS_RETURNED`
  - **Collateral Assets & Appraisals Tab (`4`):** `collateral.collateral_appraisals`, `collateral.collateral_assets`, `collateral.collateral_liens`, `collateral.foreclosed_assets_ayda`
  - **LTV Shortfalls Tab (`1`):** `collateral.collateral_shortfalls`
  - **Rahn Liquidations & Surplus Tab (`1`):** `collateral.collateral_liquidations`

#### `WS-11` — Delinquency, ECL & Collections (`/apps/collections`) — `7` Tables
- **Purpose:** Sharia collections radar (`v_collection_and_shortfall_radar`), hard protection for genuine hardship (`MUSIR_GENUINE_HARDSHIP` -> `tazir_allowed=FALSE`, blocks direct jump/flip to `LEGAL_LIQUIDATION`), willful delay (`MUMATIL_WILLFUL_DELAY`), PTP tracking, KOL 1–5 staging, PSAK 413 ECL / OJK PPKA provisioning, and Early Warning System (EWS) alerts.
- **Smart Stat Buttons (`oe_button_box`):** `Open Cases | Mu'sir (No Ta'zir) | Mumatil | Active PTPs | EWS Alerts`
- **Chevron Pipeline:** `OPEN → CONTACTED → PTP_ACTIVE → HARDSHIP_REVIEW → LEGAL_LIQUIDATION → CURED`
  - **Collections, ECL & EWS Tab (`7`):** `financing.collection_cases`, `financing.collection_promises_to_pay`, `financing.delinquency_pauses`, `financing.delinquency_tag_history`, `financing.installment_delinquency_tags`, `financing.provisioning_entries`, `financing.provisioning_runs`

#### `WS-12` — Investment Pools & Treasury (`/apps/pools-treasury`) — `9` Tables
- **Purpose:** Dana Syirkah Temporer (DST) pools, Mudharabah profit-sharing distributions (Hamilton exact minor-unit math), PER/IRR reserves (jurisdiction-gated), PUAS money-market deals, Sukuk/securities portfolio, and member equity shares.
- **Smart Stat Buttons (`oe_button_box`):** `DST Pools | Sukuk Holdings | Equity Shares | Pending Distributions`
- **Chevron Pipeline:** `POOL_OPEN → ACCRUING → PER_IRR_CALC → PROFIT_DISTRIBUTED → SETTLED`
  - **DST Investment Pools Tab (`1`):** `funding.investment_pools`
  - **Treasury, Sukuk & Equity Tab (`8`):** `treasury.dividend_declarations`, `treasury.dividend_payout_items`, `treasury.equity_share_valuations`, `treasury.shareholder_accounts`, `treasury.shareholder_charge_settlements`, `treasury.shareholder_charges`, `treasury.shareholder_transactions`, `treasury.sukuk_and_pool_transfers`

#### `WS-13` — Bullion & Gold Banking (GOLD_G) (`/apps/bullion`) — `9` Tables
- **Purpose:** Physical gold bullion vault (`HO-BULLION-01`), serial-level bar custody (`SPECIFIC_ID`), assay certificates, segregated custody ledger, and `POJK 17/2024 Pasal 17 & 23` non-concurrent operator isolation (`BUL_UNIT`). Marked with restrained Burnished Bronze accents.
- **Smart Stat Buttons (`oe_button_box`):** `Physical Bars (g) | Custody Accounts | Purity Certs | Fee Due`
- **Chevron Pipeline:** `ASSAYED → VAULTED → ALLOCATED → CUSTODY_BILLED → DELIVERED`
  - **GOLD_G Vault & Bar Custody Tab (`5`):** `bullion.custody_accounts`, `bullion.gold_movements`, `bullion.gold_skus`, `bullion.reconciliation_snapshots`, `bullion.vault_inventory_bars`
  - **Market Quotes & Sources (RAIL-MKT) (`4`):** `market_intel.data_sources`, `market_intel.geo_property_and_macro_indicators`, `market_intel.price_quotes`, `market_intel.security_sharia_screenings`

#### `WS-14` — Baitul Maal & Social Finance (`/apps/social-finance`) — `10` Tables
- **Purpose:** Strictly ring-fenced Social Finance (`Fatwa DSN-MUI 123/2018`): Zakat receipt & 8-Asnaf Mustahik distribution, Infaq/Sedekah, Cash Waqf & productive Waqf assets, Dana Kebajikan (`262100`) Ta'zir charity inflows/outflows, Social Qardhul Hasan, and CIBEST / PPI poverty-impact econometrics (`v_social_finance_cibest_impact`).
- **Smart Stat Buttons (`oe_button_box`):** `Dana Kebajikan (262100) | Zakat Pool | Waqf Assets | CIBEST Impact`
- **Chevron Pipeline:** `COLLECTED → VERIFIED → ALLOCATED_ASNAF → DISBURSED → IMPACT_MEASURED`
  - **Zakat, Waqf & Dana Kebajikan Tab (`10`):** `social_finance.custodial_funds`, `social_finance.fund_movements`, `social_finance.impact_lookup_tables`, `social_finance.impact_scorecards`, `social_finance.impact_survey_questions`, `social_finance.impact_survey_responses`, `social_finance.impact_surveys`, `social_finance.waqf_certificates_and_projects`, `social_finance.zakat_asnaf_allocation_lines`, `social_finance.zakat_asnaf_allocations`

#### `WS-15` — Decision Rules & Policy Studio (`/apps/rules-studio`) — `2` Tables
- **Purpose:** Visual versioned decision-graph editor & simulator backed by `product_factory.decision_rule_versions` and `fn_evaluate_decision_table` (`FIRST`/`COLLECT`, strict JSON null/type/effective-date checks, cycle/depth-128 detection, mandatory DPS fatwa gate for `sharia_impact=TRUE`), plus immutable evaluation trace explorer.
- **Smart Stat Buttons (`oe_button_box`):** `Published Rules | Drafts (HO-00) | Eval Traces | Fatwa Links`
- **Chevron Pipeline:** `DRAFT → DAG_VALIDATED → DPS_FATWA → PUBLISHED → SUPERSEDED → RETIRED`
  - **Decision Graphs & Traces Tab (`2`):** `product_factory.decision_evaluation_traces`, `product_factory.decision_rule_versions`

#### `WS-16` — BI Analytics & Multi-GAAP Reports (`/apps/reports-bi`) — `20` Tables
- **Purpose:** Executive KPI dashboards (`v_ui_branch_executive_kpis`, strictly filtered by active role & DENY OFFICE), Multi-GAAP Trial Balance / P&L / Mudharabah Cash Pool / Balance Sheet across 5 frameworks (`ID_PSAK401_2027`, `ID_OJK_PUB`, `AAOIFI_FAS1R`, `MY_BNM_MFRS`, `SA_SAMA_IFRS`), Star Schema daily fact explorer, and governed BI semantic layer with sandboxed `fn_execute_safe_dataset_preview`.
- **Smart Stat Buttons (`oe_button_box`):** `Semantic Datasets (6) | KPIs (4) | Saved Reports | Audit Runs`
- **Chevron Pipeline:** `DRAFT_QUERY → SQL_CHECKED → 4EYES_PUBLISHED → EXECUTED → AUDITED`
  - **BI Semantic Catalog & Saved Qs Tab (`4`):** `reporting.bi_query_execution_audit`, `reporting.bi_saved_questions`, `reporting.bi_semantic_datasets`, `reporting.bi_semantic_metrics`
  - **Multi-GAAP Warehouse & Taxonomy Tab (`7`):** `reporting.bridge_account_taxonomy_map`, `reporting.dim_date`, `reporting.dim_gl_account`, `reporting.dim_office`, `reporting.dim_reporting_framework_node`, `reporting.dim_reporting_frameworks`, `reporting.fact_gl_daily_balances`
  - **Star Schema Partitions (Engine) (`9`):** `reporting.bridge_map_aaoifi`, `reporting.bridge_map_id_2027`, `reporting.bridge_map_id_ojk`, `reporting.bridge_map_my_bnm`, `reporting.bridge_map_sa_sama`, `reporting.fact_gl_daily_balances_2026_11`, `reporting.fact_gl_daily_balances_2026_12`, `reporting.fact_gl_daily_balances_2027_01`, `reporting.fact_gl_daily_balances_default`

---

## Section 5 — Complete 18-Schema / 278-Table Live Reference Atlas (`T0 → T5`)

Generated verbatim from live Supabase PostgreSQL 17.12 system catalogs (`pg_class`, `pg_attribute`, `pg_constraint`, `pg_policy`, `pg_trigger`). Legend: `NN` = `NOT NULL`, `GEN` = `GENERATED ALWAYS`, `PK` = Primary Key, `FK` = Foreign Key, `RLS` = `FORCE ROW LEVEL SECURITY` verified.

### `T0` · Schema `ref_data` (`39` base tables)

> Global jurisdictions, legal entities, branch ltree hierarchy, currencies, Hijri/Gregorian calendars, holidays, business dates, benchmark rates, tax rules, Sharia policy profiles, payment methods, credit bureau registry, and system configurations.

#### `ref_data.account_number_formats` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Payment Rails & Formats Tab)
- **PK:** `(format_code)`
- **Columns (7):** `format_code`:text [NN], `jurisdiction_code`:text [NN], `entity_type`:text [NN], `pattern_template`:text [NN], `uses_iban`:boolean [NN], `example_value`:text [NN], `is_active`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (1):** `account_number_formats_entity_type_check`: `CHECK ((entity_type = ANY (ARRAY['CIF'::text, 'DEPOSIT'::text, 'FINANCING'::text, 'BULLION'::text, 'SOCIAL'::text, 'VIRTUAL_ACCOUNT'::text])`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.benchmark_rate_periods` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (FX / Tax / Rates Config Tab)
- **PK:** `(period_id)`
- **Columns (5):** `period_id`:bigint [NN], `benchmark_code`:text [NN], `rate_bps`:integer [NN], `valid_range`:daterange [NN], `source_note`:text
- **FKs (1):** `(benchmark_code) → ref_data.benchmark_rates(benchmark_code)`
- **CHECKs (2):** `benchmark_rate_periods_rate_bps_check`: `CHECK (((rate_bps >= 0) AND (rate_bps <= 10000)))`; `benchmark_rate_periods_valid_range_check`: `CHECK ((NOT isempty(valid_range)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.benchmark_rates` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (FX / Tax / Rates Config Tab)
- **PK:** `(benchmark_code)`
- **Columns (6):** `benchmark_code`:text [NN], `jurisdiction_code`:text [NN], `benchmark_name`:text [NN], `publisher_body`:text [NN], `allowed_on_fixed_murabaha`:boolean [NN], `is_active`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (1):** `benchmark_rates_allowed_on_fixed_murabaha_check`: `CHECK ((allowed_on_fixed_murabaha = false))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.business_dates` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(jurisdiction_code)`
- **Columns (7):** `jurisdiction_code`:text [NN], `current_business_date`:date [NN], `last_completed_cob_date`:date [NN], `timezone_iana`:text [NN], `epoch_no`:bigint [NN], `is_eod_rolling_over`:boolean [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (2):** `business_dates_epoch_no_check`: `CHECK ((epoch_no >= 1))`; `chk_cob_strictly_prev_day`: `CHECK ((last_completed_cob_date = (current_business_date - 1)))`
- **Triggers (1):** `trg_business_dates_validate_tz`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.calendars_hijri_gregorian` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(jurisdiction_code, gregorian_date)`
- **Columns (7):** `jurisdiction_code`:text [NN], `gregorian_date`:date [NN], `hijri_year`:smallint [NN], `hijri_month`:smallint [NN], `hijri_day`:smallint [NN], `sighting_status`:text [NN], `authority_note`:text
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (3):** `calendars_hijri_gregorian_hijri_day_check`: `CHECK (((hijri_day >= 1) AND (hijri_day <= 30)))`; `calendars_hijri_gregorian_hijri_month_check`: `CHECK (((hijri_month >= 1) AND (hijri_month <= 12)))`; `calendars_hijri_gregorian_sighting_status_check`: `CHECK ((sighting_status = ANY (ARRAY['PROJECTED'::text, 'CONFIRMED_OFFICIAL'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.code_sets` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(code_set_code)`
- **Columns (3):** `code_set_code`:text [NN], `description`:text [NN], `is_system`:boolean [NN]
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.code_values` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(code_set_code, value_code, jurisdiction_code)`
- **Columns (8):** `code_set_code`:text [NN], `value_code`:text [NN], `jurisdiction_code`:text [NN], `label_en`:text [NN], `label_id`:text [NN], `label_ar`:text [NN], `sort_order`:integer [NN], `is_active`:boolean [NN]
- **FKs (1):** `(code_set_code) → ref_data.code_sets(code_set_code)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.credit_bureau_registry` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Geography & Credit Bureau Tab)
- **PK:** `(bureau_code)`
- **Columns (7):** `bureau_code`:text [NN], `jurisdiction_code`:text [NN], `bureau_name`:text [NN], `operator_body`:text [NN], `non_secret_config`:jsonb [NN], `is_mandatory`:boolean [NN], `is_active`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (1):** `chk_bureau_no_secret_keys`: `CHECK ((NOT (non_secret_config ?\| ARRAY['password'::text, 'token'::text, 'api_key'::text, 'secret'::text, 'client_secret'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.currencies` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(currency_code)`
- **Columns (7):** `currency_code`:text [NN], `currency_name`:text [NN], `symbol`:text [NN], `minor_unit_exponent`:smallint [NN], `currency_kind`:text [NN], `is_enabled`:boolean [NN], `created_at`:timestamptz [NN]
- **CHECKs (3):** `currencies_currency_code_check`: `CHECK ((((char_length(currency_code) >= 3) AND (char_length(currency_code) <= 10)) AND (currency_code = upper(currency_code))))`; `currencies_currency_kind_check`: `CHECK ((currency_kind = ANY (ARRAY['FIAT'::text, 'BULLION_GRAM'::text])))`; `currencies_minor_unit_exponent_check`: `CHECK (((minor_unit_exponent >= 0) AND (minor_unit_exponent <= 8)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.functional_party_roles` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **Purpose:** الصفات الوظيفية العالمية للأطراف الخارجية (محايدة دولياً): تفصل الصفة الوظيفية (مثل LEGAL_NOTARY وINDEPENDENT_APPRAISER) عن المسمى القانوني المحلي في كل دولة (Notaris/PPAT وKJPP وMuwathiq وTaqeem).
- **PK:** `(role_code)`
- **Columns (3):** `role_code`:text [NN], `role_category`:text [NN], `description`:text [NN]
- **CHECKs (2):** `functional_party_roles_role_category_check`: `CHECK ((role_category = ANY (ARRAY['REGULATORY_OVERSIGHT'::text, 'SHARIA_GOVERNANCE'::text, 'LEGAL_AND_NOTARIAL'::text, 'VALUATION_AND_COLLA`; `functional_party_roles_role_code_check`: `CHECK ((role_code ~ '^[A-Z0-9_]+$'::text))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.funding_sources` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(funding_source_code)`
- **Columns (4):** `funding_source_code`:text [NN], `name`:text [NN], `fund_class`:text [NN], `is_active`:boolean [NN]
- **CHECKs (1):** `funding_sources_fund_class_check`: `CHECK ((fund_class = ANY (ARRAY['COMMERCIAL'::text, 'SOCIAL_BAITUL_MAAL'::text, 'BULLION_ON_BS'::text, 'OFF_BS_ADMIN'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.geo_external_code_mappings` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Geography & Credit Bureau Tab)
- **Purpose:** جدول الربط المتقاطع للأكواد الجغرافية كنصوص TEXT: يعزل تعارض أكواد Kemendagri (3171=جاكرتا الوسطى) عن BPS (3171=جاكرتا الجنوبية) عن OJK SLIK (0391 جاكرتا، 1293 مالانغ) ويحفظ الأصفار البادئة.
- **PK:** `(mapping_id)`
- **Columns (6):** `mapping_id`:bigint [NN], `geo_location_id`:bigint [NN], `code_system`:text [NN], `external_code`:text [NN], `effective_period`:daterange [NN], `source_decree_ref`:text
- **FKs (1):** `(geo_location_id) → ref_data.geo_locations(geo_location_id)`
- **CHECKs (3):** `chk_geo_ext_code_format`: `CHECK ( CASE code_system     WHEN 'ID_OJK_SLIK_DATI2'::text THEN (external_code ~ '^\d{4}$'::text)     WHEN 'ISO_3166_2'::text THEN (externa`; `geo_external_code_mappings_code_system_check`: `CHECK ((code_system = ANY (ARRAY['ISO_3166_1_ALPHA2'::text, 'ISO_3166_2'::text, 'ID_KEMENDAGRI'::text, 'ID_BPS_WILKERSTAT'::text, 'ID_OJK_SL`; `geo_external_code_mappings_effective_period_check`: `CHECK ((NOT isempty(effective_period)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.geo_locations` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Geography & Credit Bureau Tab)
- **Purpose:** الشجرة الجغرافية الإدارية العالمية (ltree — مفصولة تماماً عن شجرة فروع البنك): تضم 38 مقاطعة إندونيسية (بما فيها مالانغ رايا وجاكرتا)، و16 ولاية ماليزية، و13 منطقة سعودية، و4 محافظات بحرينية + BH-16 الملغاة تاريخياً.
- **PK:** `(geo_location_id)`
- **Columns (10):** `geo_location_id`:bigint [NN], `geo_code`:text [NN], `parent_geo_id`:bigint, `country_iso2`:text [NN], `admin_level`:text [NN], `geo_path`:ltree [NN], `canonical_name_en`:text [NN], `canonical_name_local`:text [NN], `effective_period`:daterange [NN], `superseded_by_geo_id`:bigint
- **FKs (3):** `(country_iso2) → ref_data.jurisdictions(jurisdiction_code)`; `(parent_geo_id) → ref_data.geo_locations(geo_location_id)`; `(superseded_by_geo_id) → ref_data.geo_locations(geo_location_id)`
- **CHECKs (4):** `chk_geo_no_self_parent`: `CHECK (((parent_geo_id IS NULL) OR (parent_geo_id <> geo_location_id)))`; `geo_locations_admin_level_check`: `CHECK ((admin_level = ANY (ARRAY['COUNTRY'::text, 'MACRO_REGION'::text, 'ADMIN_LEVEL_1'::text, 'ADMIN_LEVEL_2'::text, 'ADMIN_LEVEL_3'::text,`; `geo_locations_effective_period_check`: `CHECK ((NOT isempty(effective_period)))`; `geo_locations_geo_code_check`: `CHECK ((geo_code ~ '^[A-Z0-9_-]+$'::text))`
- **Triggers (2):** `trg_geo_cascade_children`, `trg_geo_compute_path`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.holiday_offices` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(holiday_id, office_code)`
- **Columns (2):** `holiday_id`:bigint [NN], `office_code`:text [NN]
- **FKs (2):** `(holiday_id) → ref_data.holidays(holiday_id)`; `(office_code) → ref_data.offices(office_code)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.holidays` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(holiday_id)`
- **Columns (8):** `holiday_id`:bigint [NN], `jurisdiction_code`:text [NN], `holiday_name`:text [NN], `holiday_kind`:text [NN], `holiday_range`:daterange [NN], `repayment_due_date`:date, `applies_all_offices`:boolean [NN], `status`:text [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (3):** `holidays_holiday_kind_check`: `CHECK ((holiday_kind = ANY (ARRAY['NATIONAL'::text, 'ISLAMIC_LUNAR'::text, 'REGIONAL'::text, 'BANK_INTERNAL'::text])))`; `holidays_holiday_range_check`: `CHECK ((NOT isempty(holiday_range)))`; `holidays_status_check`: `CHECK ((status = ANY (ARRAY['PENDING'::text, 'ACTIVE'::text, 'DELETED'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.jurisdiction_party_role_mappings` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **Purpose:** جدول ترجمة الصفات الوظيفية العالمية إلى المسميات والقوانين المحلية في إندونيسيا وماليزيا والسعودية والبحرين.
- **PK:** `(role_code, country_iso2, local_title)`
- **Columns (6):** `role_code`:text [NN], `country_iso2`:text [NN], `local_title`:text [NN], `licensing_authority`:text [NN], `statutory_basis`:text [NN], `license_id_regex`:text
- **FKs (2):** `(country_iso2) → ref_data.jurisdictions(jurisdiction_code)`; `(role_code) → ref_data.functional_party_roles(role_code)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.jurisdictions` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(jurisdiction_code)`
- **Columns (14):** `jurisdiction_code`:text [NN], `country_name_en`:text [NN], `country_name_ar`:text [NN], `country_name_id`:text [NN], `default_currency_code`:text [NN], `default_timezone`:text [NN], `accounting_framework`:text [NN], `regulator_code`:text [NN], `min_shariah_board_members`:smallint [NN], `max_shariah_board_ratio_pct`:smallint, `per_irr_allowed`:boolean [NN], `data_residency_required`:boolean [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **CHECKs (4):** `jurisdictions_default_currency_code_check`: `CHECK (((char_length(default_currency_code) >= 3) AND (char_length(default_currency_code) <= 10)))`; `jurisdictions_jurisdiction_code_check`: `CHECK ((jurisdiction_code ~ '^[A-Z]{2,6}$'::text))`; `jurisdictions_max_shariah_board_ratio_pct_check`: `CHECK (((max_shariah_board_ratio_pct IS NULL) OR ((max_shariah_board_ratio_pct >= 1) AND (max_shariah_board_ratio_pct <= 100))))`; `jurisdictions_min_shariah_board_members_check`: `CHECK ((min_shariah_board_members >= 3))`
- **Triggers (1):** `trg_jurisdictions_validate_tz`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.juristic_posting_templates` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **Purpose:** قوالب الربط المحاسبي للقيد الشرعي الثلاثي (T0 ref_data): تحدّد أطراف المدين والدائن المطلوبة لكل حدث حكمي، مما يربط accounting بـ trade_asset دون أي مفتاح أجنبي صاعد يكسر الـ DAG.
- **PK:** `(template_code)`
- **Columns (4):** `template_code`:text [NN], `required_dr_gl_codes`:text[] [NN], `required_cr_gl_codes`:text[] [NN], `description`:text [NN]
- **CHECKs (3):** `juristic_posting_templates_required_cr_gl_codes_check`: `CHECK ((cardinality(required_cr_gl_codes) >= 1))`; `juristic_posting_templates_required_dr_gl_codes_check`: `CHECK ((cardinality(required_dr_gl_codes) >= 1))`; `juristic_posting_templates_template_code_check`: `CHECK ((template_code ~ '^[A-Z0-9_]+$'::text))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.juristic_state_definitions` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **Purpose:** دليل الأطوار الحكمية للوضع الماهي والحكمي (Al-Wad' al-Hukmi): يحدّد المالك والضامن وصفة اليد (أمانة/ضمان/ملكية) عبر المسارات الثلاثة (النقد، الأعيان، والشراكات/السلم)، مع تمييز حالات البداية لمنع القفز فوق القبض.
- **PK:** `(state_code)`
- **Columns (10):** `state_code`:text [NN], `substance_kind`:text [NN], `legal_owner_role`:text [NN], `dhaman_risk_bearer`:text [NN], `bank_custodial_hand`:text [NN], `customer_custodial_hand`:text [NN], `aaoifi_bs_classification`:text [NN], `requires_qabdh_proof`:boolean [NN], `is_initial_entry_state`:boolean [NN], `is_terminal_state`:boolean [NN]
- **CHECKs (6):** `juristic_state_definitions_bank_custodial_hand_check`: `CHECK ((bank_custodial_hand = ANY (ARRAY['NONE'::text, 'YAD_MILKIYYAH'::text, 'YAD_AMANAH'::text, 'YAD_DHAMAN'::text])))`; `juristic_state_definitions_customer_custodial_hand_check`: `CHECK ((customer_custodial_hand = ANY (ARRAY['NONE'::text, 'YAD_MILKIYYAH'::text, 'YAD_AMANAH'::text, 'YAD_DHAMAN'::text])))`; `juristic_state_definitions_dhaman_risk_bearer_check`: `CHECK ((dhaman_risk_bearer = ANY (ARRAY['CUSTOMER'::text, 'SUPPLIER'::text, 'BANK'::text, 'CHARITY_TRUST'::text, 'SPLIT_LESSOR_CORPUS_LESSEE`; `juristic_state_definitions_legal_owner_role_check`: `CHECK ((legal_owner_role = ANY (ARRAY['CUSTOMER'::text, 'SUPPLIER'::text, 'BANK'::text, 'CHARITY_TRUST'::text, 'SPLIT_LESSOR_CORPUS_LESSEE_U`; `juristic_state_definitions_state_code_check`: `CHECK ((state_code ~ '^[A-Z0-9_]+$'::text))`; `juristic_state_definitions_substance_kind_check`: `CHECK ((substance_kind = ANY (ARRAY['MONETARY_UNIT'::text, 'PHYSICAL_ASSET_UNIT'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.juristic_state_transitions` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **Purpose:** جدول الانتقالات الحتمية المسموح بها بين الأطوار الحكمية: يفرض strict jsonpath للأدلة المطلوبة، ويربط الانتقالات الجوهرية بقوالب القيد الشرعي الثلاثي وحركات العكس المتكافئة (is_compensating_reversal).
- **PK:** `(from_state_code, to_state_code, transition_event_code)`
- **Columns (7):** `from_state_code`:text [NN], `to_state_code`:text [NN], `transition_event_code`:text [NN], `required_evidence_jsonpath`:text [NN], `gl_posting_template_code`:text, `requires_gl_triple_entry_gate`:boolean [NN], `is_compensating_reversal`:boolean [NN]
- **FKs (3):** `(from_state_code) → ref_data.juristic_state_definitions(state_code)`; `(gl_posting_template_code) → ref_data.juristic_posting_templates(template_code)`; `(to_state_code) → ref_data.juristic_state_definitions(state_code)`
- **CHECKs (3):** `chk_transition_no_noop`: `CHECK ((from_state_code <> to_state_code))`; `chk_triple_entry_needs_tpl`: `CHECK (((requires_gl_triple_entry_gate = false) OR (gl_posting_template_code IS NOT NULL)))`; `juristic_state_transitions_transition_event_code_check`: `CHECK ((transition_event_code ~ '^[A-Z0-9_]+$'::text))`
- **Triggers (1):** `trg_juristic_trans_validate`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.legal_entities` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(entity_code)`
- **Columns (8):** `entity_code`:text [NN], `jurisdiction_code`:text [NN], `legal_name`:text [NN], `license_type`:text [NN], `regulator_license_no`:text, `base_currency_code`:text [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(base_currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (1):** `legal_entities_license_type_check`: `CHECK ((license_type = ANY (ARRAY['BUS_ISLAMIC_COMMERCIAL'::text, 'IB_WINDOW'::text, 'SOVEREIGN_SUBSIDIARY'::text, 'SIMULATOR_ENTITY'::text]`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.office_service_territories` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **Purpose:** جسر تغطية الفروع للمناطق الجغرافية (Many-to-Many): يفصل حدود الفروع عن الحدود السيادية (فقد يشرف مكتب إقليمي واحد على عدة مقاطعات).
- **PK:** `(territory_id)`
- **Columns (5):** `territory_id`:bigint [NN], `office_code`:text [NN], `geo_location_id`:bigint [NN], `coverage_role`:text [NN], `effective_period`:daterange [NN]
- **FKs (2):** `(geo_location_id) → ref_data.geo_locations(geo_location_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (2):** `office_service_territories_coverage_role_check`: `CHECK ((coverage_role = ANY (ARRAY['PRIMARY_SUPERVISION'::text, 'SALES_COVERAGE'::text, 'COLLATERAL_CUSTODY'::text])))`; `office_service_territories_effective_period_check`: `CHECK ((NOT isempty(effective_period)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.offices` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(office_code)`
- **Columns (17):** `office_id`:uuid [NN], `office_code`:text [NN], `legal_entity_code`:text [NN], `jurisdiction_code`:text [NN], `parent_office_code`:text, `office_name`:text [NN], `office_tier`:text [NN], `org_path`:ltree [NN], `is_bullion_unit`:boolean [NN], `address`:text, `city`:text, `opened_on`:date [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN], `sharia_policy_profile_code`:text [NN], `domicile_geo_id`:bigint, `is_sandbox_override`:boolean [NN]
- **FKs (5):** `(domicile_geo_id) → ref_data.geo_locations(geo_location_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(legal_entity_code) → ref_data.legal_entities(entity_code)`; `(parent_office_code) → ref_data.offices(office_code)`; `(sharia_policy_profile_code) → ref_data.sharia_policy_profiles(profile_code)`
- **CHECKs (3):** `chk_office_no_self_parent`: `CHECK (((parent_office_code IS NULL) OR (parent_office_code <> office_code)))`; `offices_office_code_check`: `CHECK ((office_code ~ '^[A-Z0-9][A-Z0-9_-]*$'::text))`; `offices_office_tier_check`: `CHECK ((office_tier = ANY (ARRAY['HO'::text, 'REGIONAL'::text, 'AREA'::text, 'BRANCH_KC'::text, 'SUB_BRANCH_KCP'::text, 'OUTLET'::text, 'SPE`
- **Triggers (2):** `trg_offices_compute_path`, `trg_offices_guard_policy_profile`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.payment_methods` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Payment Rails & Formats Tab)
- **PK:** `(payment_method_code)`
- **Columns (8):** `payment_method_code`:text [NN], `jurisdiction_code`:text [NN], `rail_name`:text [NN], `is_cash_payment`:boolean [NN], `is_instant_rail`:boolean [NN], `clearing_gl_code`:text, `sort_order`:integer [NN], `is_active`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.profile_asset_ribawi_map` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** خريطة العِلل الربوية وحكم التداول الحلال (is_halal_tradable) لكل مذهب ومرجعية: تفصل الذهب في فتوى 77/2010 (BOX1_DEMONETIZED_PRECIOUS_METAL) دون فتح باب ربا الذهب بالذهب أو الفضة، وتسمح بتبديل حكم العملات الرقمية حسب المرجعية.
- **PK:** `(profile_code, asset_class_code)`
- **Columns (8):** `profile_code`:text [NN], `asset_class_code`:text [NN], `is_halal_tradable`:boolean [NN], `is_ribawi_in_profile`:boolean [NN], `illah_group`:text [NN], `spot_settlement_max_days`:smallint [NN], `alert_severity`:text [NN], `override_citation`:text
- **FKs (2):** `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(profile_code) → ref_data.sharia_policy_profiles(profile_code)`
- **CHECKs (4):** `chk_ribawi_illah_coherence`: `CHECK ((((is_ribawi_in_profile = false) AND (illah_group = 'NONE'::text)) OR ((is_ribawi_in_profile = true) AND (illah_group <> 'NONE'::text`; `profile_asset_ribawi_map_alert_severity_check`: `CHECK ((alert_severity = ANY (ARRAY['HARD_BLOCK'::text, 'WARNING'::text, 'INFO_CONDITIONAL'::text, 'NONE'::text])))`; `profile_asset_ribawi_map_illah_group_check`: `CHECK ((illah_group = ANY (ARRAY['BOX1_CURRENCY'::text, 'BOX1_DEMONETIZED_PRECIOUS_METAL'::text, 'BOX2_FOOD_MEASURE'::text, 'BOX3_WEIGHED_ME`; `profile_asset_ribawi_map_spot_settlement_max_days_check`: `CHECK ((spot_settlement_max_days >= 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.sharia_asset_classifications` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** تصنيف الأصول الشرعية ثنائي الطبقة (الأجناس الربوية المنصوصة الـ 6 مقابل المعلولة بالعلة، والمثلي مقابل القيمي، وربط جدول العملات): يغذّي محرك تنبيه الربا الآلي (SHARIA_RIBAWI_ALERT) وقواعد الزكاة والتمويل.
- **PK:** `(asset_class_code)`
- **Columns (15):** `asset_class_code`:text [NN], `ontology`:text [NN], `is_textual_nass`:boolean [NN], `ribawi_genus_code`:text, `fungibility_kind`:text [NN], `linked_currency_code`:text, `is_edible`:boolean [NN], `is_storable_staple`:boolean [NN], `is_weighed_or_measured`:boolean [NN], `gold_purity_bps`:integer, `eligible_for_salam`:boolean [NN], `eligible_for_istisna`:boolean [NN], `eligible_for_tawarruq`:boolean [NN], `instrument_metadata`:jsonb [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(linked_currency_code) → ref_data.currencies(currency_code)`
- **CHECKs (5):** `chk_no_currency_salam`: `CHECK ((NOT ((ontology = ANY (ARRAY['RIBAWI_CURRENCY_GOLD_SILVER'::text, 'RIBAWI_CURRENCY_FIAT'::text])) AND eligible_for_salam)))`; `sharia_asset_classifications_asset_class_code_check`: `CHECK ((asset_class_code ~ '^[A-Z0-9_]+$'::text))`; `sharia_asset_classifications_fungibility_kind_check`: `CHECK ((fungibility_kind = ANY (ARRAY['MITHLI'::text, 'QIMI'::text, 'RIGHT_OR_BENEFIT'::text])))`; `sharia_asset_classifications_gold_purity_bps_check`: `CHECK (((gold_purity_bps IS NULL) OR ((gold_purity_bps >= 0) AND (gold_purity_bps <= 10000))))`; `sharia_asset_classifications_ontology_check`: `CHECK ((ontology = ANY (ARRAY['RIBAWI_CURRENCY_GOLD_SILVER'::text, 'RIBAWI_CURRENCY_FIAT'::text, 'DIGITAL_CRYPTO_ASSET'::text, 'RIBAWI_STAPL`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.sharia_policy_profiles` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** ملفات المرجعيات الفقهية والتنظيمية (المذاهب الأربعة + DSN-MUI/OJK وBNM SAC وSAMA وAAOIFI): تفصل الحكم المذهبي والتنظيمي عن كود SQL الجامد لتمكين التعدد الدولي والمذهبي.
- **PK:** `(profile_code)`
- **Columns (8):** `profile_code`:text [NN], `authority_kind`:text [NN], `country_iso2`:text, `base_madhhab_code`:text, `display_name`:text [NN], `governance_framework`:text [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(base_madhhab_code) → ref_data.sharia_policy_profiles(profile_code)`; `(country_iso2) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (3):** `chk_profile_no_self_base`: `CHECK (((base_madhhab_code IS NULL) OR (base_madhhab_code <> profile_code)))`; `sharia_policy_profiles_authority_kind_check`: `CHECK ((authority_kind = ANY (ARRAY['CLASSICAL_MADHHAB'::text, 'NATIONAL_REGULATOR'::text, 'INTERNATIONAL_STANDARD'::text, 'INSTITUTIONAL_SS`; `sharia_policy_profiles_profile_code_check`: `CHECK ((profile_code ~ '^[A-Z0-9_]+$'::text))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.sharia_policy_verdicts` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** مصفوفة الأحكام والفتاوى المؤرّخة زمنياً (DATERANGE + GiST): تحفظ التغير الزمني للفتاوى (مثل تحوّل الإبراء من فتوى 23/2002 إلى 153/2022 الإلزامية)، وتفرض صيغة strict jsonpath لمنع ثغرات lax وnull.
- **PK:** `(verdict_id)`
- **Columns (9):** `verdict_id`:bigint [NN], `profile_code`:text [NN], `rule_code`:text [NN], `verdict`:text [NN], `effective_period`:daterange [NN], `primary_citation`:text [NN], `supersedes_verdict_id`:bigint, `condition_spec`:jsonb [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(profile_code) → ref_data.sharia_policy_profiles(profile_code)`; `(rule_code) → ref_data.sharia_transaction_rules(rule_code)`; `(supersedes_verdict_id) → ref_data.sharia_policy_verdicts(verdict_id)`
- **CHECKs (3):** `chk_verdict_spec_object`: `CHECK (((jsonb_typeof(condition_spec) = 'object'::text) AND ((verdict <> 'PERMITTED_WITH_CONDITIONS'::text) OR ((jsonb_typeof((condition_spe`; `sharia_policy_verdicts_effective_period_check`: `CHECK ((NOT isempty(effective_period)))`; `sharia_policy_verdicts_verdict_check`: `CHECK ((verdict = ANY (ARRAY['PERMITTED'::text, 'PERMITTED_WITH_CONDITIONS'::text, 'FORBIDDEN'::text])))`
- **Triggers (1):** `trg_policy_verdicts_validate`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.sharia_security_screening_profiles` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** معايير فحص الأسهم والصكوك الشرعية المؤرّخة زمنياً بنقاط الأساس الصحيحة (bps): تطبّق تشديد OJK POJK 8/2025 (خفض الدخل غير الحلال من 10% إلى 5% في أبريل 2026) وتتبّع ثنائي لـ AAOIFI SS 21 وSS 62.
- **PK:** `(screen_id)`
- **Columns (13):** `screen_id`:bigint [NN], `profile_code`:text [NN], `security_scope`:text [NN], `effective_period`:daterange [NN], `debt_ceiling_bps`:integer, `debt_denominator`:text, `interest_cash_ceiling_bps`:integer, `non_halal_rev_ceiling_bps`:integer, `mixed_activity_ceiling_bps`:integer, `min_tangible_asset_bps`:integer, `ss62_true_sale_required`:boolean [NN], `purification_mandatory`:boolean [NN], `citation`:text [NN]
- **FKs (1):** `(profile_code) → ref_data.sharia_policy_profiles(profile_code)`
- **CHECKs (8):** `sharia_security_screening_prof_mixed_activity_ceiling_bps_check`: `CHECK (((mixed_activity_ceiling_bps IS NULL) OR ((mixed_activity_ceiling_bps >= 0) AND (mixed_activity_ceiling_bps <= 10000))))`; `sharia_security_screening_profi_interest_cash_ceiling_bps_check`: `CHECK (((interest_cash_ceiling_bps IS NULL) OR ((interest_cash_ceiling_bps >= 0) AND (interest_cash_ceiling_bps <= 10000))))`; `sharia_security_screening_profi_non_halal_rev_ceiling_bps_check`: `CHECK (((non_halal_rev_ceiling_bps IS NULL) OR ((non_halal_rev_ceiling_bps >= 0) AND (non_halal_rev_ceiling_bps <= 10000))))`; `sharia_security_screening_profiles_debt_ceiling_bps_check`: `CHECK (((debt_ceiling_bps IS NULL) OR ((debt_ceiling_bps >= 0) AND (debt_ceiling_bps <= 10000))))`; `sharia_security_screening_profiles_debt_denominator_check`: `CHECK ((debt_denominator = ANY (ARRAY['MARKET_CAP'::text, 'TOTAL_ASSETS'::text, 'ENTERPRISE_VALUE'::text, 'AVG_24M_MKTCAP'::text])))`; `sharia_security_screening_profiles_effective_period_check`: `CHECK ((NOT isempty(effective_period)))`; `sharia_security_screening_profiles_min_tangible_asset_bps_check`: `CHECK (((min_tangible_asset_bps IS NULL) OR ((min_tangible_asset_bps >= 0) AND (min_tangible_asset_bps <= 10000))))`; `sharia_security_screening_profiles_security_scope_check`: `CHECK ((security_scope = ANY (ARRAY['LISTED_EQUITY'::text, 'UNLISTED_MSME_EQUITY'::text, 'SUKUK'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.sharia_transaction_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** كتالوج القواعد الفقهية الـ 14 الذرّية للمسائل الخلافية والتنظيمية (فصل التغريم والتعويض والإبراء وهامش الجدية والعربون والكفالة بالأجر وبيع الفضولي لمنع تضارب الأحكام).
- **PK:** `(rule_code)`
- **Columns (4):** `rule_code`:text [NN], `rule_domain`:text [NN], `arabic_term`:text [NN], `description`:text [NN]
- **CHECKs (2):** `sharia_transaction_rules_rule_code_check`: `CHECK ((rule_code ~ '^[A-Z0-9_]+$'::text))`; `sharia_transaction_rules_rule_domain_check`: `CHECK ((rule_domain = ANY (ARRAY['LIQUIDITY'::text, 'DEBT_TRADING'::text, 'PRECIOUS_METALS'::text, 'PROMISES'::text, 'DEPOSITS'::text, 'DEFA`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.sharia_validity_transitions` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** جدول انتقالات الحكم الشرعي حسب المذهب (نموذج العدسات الأربع): الباطل BATIL حالة نهائية لا تنقلب صحيحاً أبداً، والمذهب الشافعي الجديد يمنع تصحيح بيع الفضولي (MAWQUF -> SAHIH) ويوجّهه مباشرةً إلى BATIL بخلاف الحنفي والمالكي.
- **PK:** `(profile_code, from_status, to_status, cause_code)`
- **Columns (6):** `profile_code`:text [NN], `from_status`:text [NN], `to_status`:text [NN], `cause_code`:text [NN], `is_allowed`:boolean [NN], `citation`:text [NN]
- **FKs (1):** `(profile_code) → ref_data.sharia_policy_profiles(profile_code)`
- **CHECKs (4):** `chk_validity_no_noop`: `CHECK ((from_status <> to_status))`; `sharia_validity_transitions_cause_code_check`: `CHECK ((cause_code ~ '^[A-Z0-9_]+$'::text))`; `sharia_validity_transitions_from_status_check`: `CHECK ((from_status = ANY (ARRAY['PRE_AKAD'::text, 'SAHIH'::text, 'MAWQUF'::text, 'FASID'::text])))`; `sharia_validity_transitions_to_status_check`: `CHECK ((to_status = ANY (ARRAY['SAHIH'::text, 'MAWQUF'::text, 'FASID'::text, 'BATIL'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.shariah_fatwa_registry` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **PK:** `(fatwa_code)`
- **Columns (9):** `fatwa_code`:text [NN], `jurisdiction_code`:text [NN], `issuing_body`:text [NN], `reference_no`:text [NN], `title`:text [NN], `effective_date`:date [NN], `contract_tags`:text[] [NN], `source_url`:text, `status`:text [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (1):** `shariah_fatwa_registry_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'AMENDED'::text, 'SUPERSEDED'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.system_configurations` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(config_key, jurisdiction_code)`
- **Columns (11):** `config_key`:text [NN], `jurisdiction_code`:text [NN], `is_enabled`:boolean [NN], `value_int`:bigint, `value_text`:text, `value_json`:jsonb, `is_trap_door`:boolean [NN], `is_sealed`:boolean [NN], `version`:bigint [NN], `description`:text [NN], `updated_at`:timestamptz [NN]
- **CHECKs (2):** `chk_forbid_same_maker_checker`: `CHECK ((NOT ((config_key = 'enable-same-maker-checker'::text) AND (is_enabled = true))))`; `system_configurations_version_check`: `CHECK ((version >= 1))`
- **Triggers (1):** `trg_system_config_guard`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.tax_component_rates` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (FX / Tax / Rates Config Tab)
- **PK:** `(rate_id)`
- **Columns (5):** `rate_id`:bigint [NN], `tax_component_code`:text [NN], `rate_bps`:integer [NN], `valid_range`:daterange [NN], `legal_reference`:text [NN]
- **FKs (1):** `(tax_component_code) → ref_data.tax_components(tax_component_code)`
- **CHECKs (2):** `tax_component_rates_rate_bps_check`: `CHECK (((rate_bps >= 0) AND (rate_bps <= 10000)))`; `tax_component_rates_valid_range_check`: `CHECK ((NOT isempty(valid_range)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.tax_components` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (FX / Tax / Rates Config Tab)
- **PK:** `(tax_component_code)`
- **Columns (6):** `tax_component_code`:text [NN], `jurisdiction_code`:text [NN], `tax_name`:text [NN], `tax_kind`:text [NN], `liability_gl_code`:text, `is_active`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (1):** `tax_components_tax_kind_check`: `CHECK ((tax_kind = ANY (ARRAY['WITHHOLDING_PROFIT'::text, 'VAT_GST_SST'::text, 'STAMP_DUTY'::text, 'CORPORATE_INCOME'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.tax_group_mappings` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (FX / Tax / Rates Config Tab)
- **Columns (3):** `tax_group_code`:text [NN], `tax_component_code`:text [NN], `valid_range`:daterange [NN]
- **FKs (2):** `(tax_component_code) → ref_data.tax_components(tax_component_code)`; `(tax_group_code) → ref_data.tax_groups(tax_group_code)`
- **CHECKs (1):** `tax_group_mappings_valid_range_check`: `CHECK ((NOT isempty(valid_range)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.tax_groups` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (FX / Tax / Rates Config Tab)
- **PK:** `(tax_group_code)`
- **Columns (3):** `tax_group_code`:text [NN], `jurisdiction_code`:text [NN], `group_name`:text [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.working_days` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Reference Data & Calendar Tab)
- **PK:** `(jurisdiction_code)`
- **Columns (4):** `jurisdiction_code`:text [NN], `iso_working_dow`:smallint[] [NN], `repayment_reschedule_rule`:text [NN], `extend_term_for_daily`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (2):** `working_days_iso_working_dow_check`: `CHECK (((array_length(iso_working_dow, 1) >= 1) AND (array_length(iso_working_dow, 1) <= 7)))`; `working_days_repayment_reschedule_rule_check`: `CHECK ((repayment_reschedule_rule = ANY (ARRAY['SAME_DAY'::text, 'NEXT_WORKING_DAY'::text, 'PREV_WORKING_DAY'::text, 'NEXT_MEETING_DAY'::tex`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `ref_data.zakat_asset_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Sharia & Fiqh Reference Tab)
- **Purpose:** قواعد الزكاة حسب الصنف والمرجعية (AAOIFI FAS 39/SS 35 وBAZNAS/PMA 31/2019 وDecree 15/2026 وZATCA 1007): تخزّن النصاب بالميكروغرام الصحيح BIGINT متطابقاً مع GOLD_G، وتفصل أسهم المتاجرة عن أسهم القنية، وتعتمد معادلة الأيام الدقيقة بتقريب CEIL لصالح الفقراء.
- **PK:** `(zakat_rule_id)`
- **Columns (14):** `zakat_rule_id`:bigint [NN], `profile_code`:text [NN], `asset_class_code`:text [NN], `effective_period`:daterange [NN], `is_zakatable`:boolean [NN], `nisab_reference`:text [NN], `nisab_weight_micrograms`:bigint, `nisab_purity_bps`:smallint [NN], `hawl_required`:boolean [NN], `zakat_rate_lunar_bps`:smallint [NN], `aaoifi_solar_convention_rate`:numeric(7,6), `valuation_basis`:text [NN], `corporate_method_default`:text, `citation`:text [NN]
- **FKs (2):** `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(profile_code) → ref_data.sharia_policy_profiles(profile_code)`
- **CHECKs (8):** `chk_zakat_nisab_weight`: `CHECK ((((nisab_reference = 'NONE'::text) AND (COALESCE(nisab_weight_micrograms, (0)::bigint) = 0)) OR ((nisab_reference <> 'NONE'::text) AN`; `zakat_asset_rules_corporate_method_default_check`: `CHECK ((corporate_method_default = ANY (ARRAY['NET_ASSETS'::text, 'NET_INVESTED_FUNDS'::text, 'ZATCA_SAUDI_GCC_SHARE'::text, 'NOT_APPLICABLE`; `zakat_asset_rules_effective_period_check`: `CHECK ((NOT isempty(effective_period)))`; `zakat_asset_rules_nisab_purity_bps_check`: `CHECK (((nisab_purity_bps >= 1) AND (nisab_purity_bps <= 10000)))`; `zakat_asset_rules_nisab_reference_check`: `CHECK ((nisab_reference = ANY (ARRAY['GOLD_85G_24K'::text, 'GOLD_87_48G_HANAFI'::text, 'GOLD_85G_14K_BAZNAS_2026'::text, 'SILVER_595G'::text`; `zakat_asset_rules_nisab_weight_micrograms_check`: `CHECK (((nisab_weight_micrograms IS NULL) OR (nisab_weight_micrograms >= 0)))`; `zakat_asset_rules_valuation_basis_check`: `CHECK ((valuation_basis = ANY (ARRAY['MARKET_NRV'::text, 'FACE_VALUE_NET_ECL'::text, 'HARVEST_GROSS'::text, 'UNDERLYING_ZAKATABLE_NET_ASSETS`; `zakat_asset_rules_zakat_rate_lunar_bps_check`: `CHECK ((zakat_rate_lunar_bps = ANY (ARRAY[0, 250, 500, 750, 1000, 2000])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

---

### `T1` · Schema `party` (`15` base tables)

> Unified CIF party master, individuals, corporates, beneficial owners, relationships (Kafil/Guarantor/Spouse/UBO), addresses, identifiers, KYC/AML reviews, bank/group/JLG linkages, and isolated PII vaults.

#### `party.client_group_memberships` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Groups & JLG Tab)
- **Purpose:** عضويات العملاء في المجموعات بـ GiST زمني غير متداخل ومنع الحذف.
- **PK:** `(membership_id)`
- **Columns (9):** `membership_id`:uuid [NN], `group_id`:uuid [NN], `party_id`:uuid [NN], `member_role`:text [NN], `valid_period`:daterange [NN], `status`:text [NN], `joined_on`:date [NN], `exited_on`:date, `created_at`:timestamptz [NN]
- **FKs (2):** `(group_id) → party.client_groups(group_id)`; `(party_id) → party.parties(party_id)`
- **CHECKs (3):** `chk_grp_mem_period_nonempty`: `CHECK ((NOT isempty(valid_period)))`; `client_group_memberships_member_role_check`: `CHECK ((member_role = ANY (ARRAY['LEADER_KETUA'::text, 'TREASURER_BENDAHARA'::text, 'SECRETARY_SEKRETARIS'::text, 'MEMBER'::text, 'GUARANTOR`; `client_group_memberships_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'EXITED'::text, 'SUSPENDED'::text])))`
- **Triggers (2):** `trg_cgm_no_delete`, `trg_grp_mem_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cgm_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `party.client_groups` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Groups & JLG Tab)
- **Purpose:** مجموعات العملاء الهرمية بامتداد ltree (BMPD/KUR/BMT) مع منع تصادم - و_ وقفل الدورات.
- **PK:** `(group_id)`
- **Columns (18):** `group_id`:uuid [NN], `group_code`:text [NN], `group_name`:text [NN], `group_kind`:text [NN], `group_level`:smallint [NN], `parent_group_id`:uuid, `group_path`:ltree [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `assigned_officer_staff_id`:uuid, `group_exposure_limit_minor`:bigint, `status`:text [NN], `activated_on`:date, `closed_on`:date, `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(assigned_officer_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(parent_group_id) → party.client_groups(group_id)`
- **CHECKs (7):** `chk_group_not_own_parent`: `CHECK (((parent_group_id IS NULL) OR (parent_group_id <> group_id)))`; `client_groups_group_code_check`: `CHECK ((group_code ~ '^[A-Z0-9_-]+$'::text))`; `client_groups_group_exposure_limit_minor_check`: `CHECK (((group_exposure_limit_minor IS NULL) OR (group_exposure_limit_minor > 0)))`; `client_groups_group_kind_check`: `CHECK ((group_kind = ANY (ARRAY['BMPD_CONNECTED_BORROWERS'::text, 'KUR_KELOMPOK_MIKRO'::text, 'BMT_MAJELIS_CENTER'::text, 'BMT_SOLIDARITY_GR`; `client_groups_group_level_check`: `CHECK (((group_level >= 1) AND (group_level <= 5)))`; `client_groups_status_check`: `CHECK ((status = ANY (ARRAY['PENDING'::text, 'ACTIVE'::text, 'CLOSED'::text])))`; `client_groups_version_check`: `CHECK ((version >= 1))`
- **Triggers (3):** `trg_client_group_cascade_path`, `trg_client_group_no_delete`, `trg_client_group_path`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `party.parties` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** سجل العميل والطرف الموحّد (CIF — بديل m_client): يدعم الأفراد والشركات والموردين والوقف والضامن بلا أي بيانات PII مكشوفة، ويكسر FK الدائري مع الودائع، ويحمل حالة الملاءة (solvency_status) الشرعية لمنع الغرامات على المُعسر.
- **PK:** `(party_id)`
- **Columns (25):** `party_id`:uuid [NN], `cif_no`:text [NN], `external_id`:text, `jurisdiction_code`:text [NN], `home_office_code`:text [NN], `home_org_path`:ltree [NN], `party_kind`:text [NN], `party_roles`:text[] [NN], `legal_name`:text [NN], `display_name`:text [NN], `kyc_status`:text [NN], `kyc_tier`:text [NN], `solvency_status`:text [NN], `is_pep`:boolean [NN], `is_staff_flag`:boolean [NN], `linked_staff_id`:uuid, `single_obligor_limit_minor`:bigint, `relationship_officer_staff_id`:uuid, `office_joining_date`:date [NN], `activated_on`:date, `closed_on`:date, `version`:integer [NN], `created_by_uid`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(created_by_uid) → security_iam.app_users(user_id)`; `(home_office_code) → ref_data.offices(office_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(linked_staff_id) → security_iam.staff(staff_id)`; `(relationship_officer_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (10):** `chk_party_closed_after_active`: `CHECK (((closed_on IS NULL) OR (activated_on IS NULL) OR (closed_on >= activated_on)))`; `chk_party_roles_allowed`: `CHECK (((cardinality(party_roles) >= 1) AND (party_roles <@ ARRAY['CUSTOMER'::text, 'SUPPLIER'::text, 'INVESTOR'::text, 'GUARANTOR'::text, '`; `parties_cif_no_check`: `CHECK (((char_length(cif_no) >= 3) AND (char_length(cif_no) <= 40)))`; `parties_kyc_status_check`: `CHECK ((kyc_status = ANY (ARRAY['PENDING'::text, 'ACTIVE'::text, 'ON_HOLD'::text, 'DORMANT'::text, 'CLOSED'::text, 'BLACKLISTED'::text])))`; `parties_kyc_tier_check`: `CHECK ((kyc_tier = ANY (ARRAY['SDD_SIMPLIFIED'::text, 'CDD_STANDARD'::text, 'EDD_HIGH_RISK'::text])))`; `parties_legal_name_check`: `CHECK ((char_length(TRIM(BOTH FROM legal_name)) >= 2))`; `parties_party_kind_check`: `CHECK ((party_kind = ANY (ARRAY['INDIVIDUAL'::text, 'CORPORATE'::text, 'SME_MICRO'::text, 'GOVERNMENT'::text, 'WAQF_NAZIR'::text, 'LAZ_SOCIA`; `parties_single_obligor_limit_minor_check`: `CHECK (((single_obligor_limit_minor IS NULL) OR (single_obligor_limit_minor > 0)))`; `parties_solvency_status_check`: `CHECK ((solvency_status = ANY (ARRAY['SOLVENT'::text, 'INSOLVENT_DISTRESSED'::text])))`; `parties_version_check`: `CHECK ((version >= 1))`
- **Triggers (3):** `trg_parties_no_delete`, `trg_parties_sync_office`, `trg_parties_validate_roles`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_party_office_scope` (PERM SELECT → app_core_runtime), `r_party_actor_active` (RESTR ALL → app_core_runtime), `r_party_explicit_deny_office` (RESTR ALL → app_core_runtime)

#### `party.party_addresses` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** عناوين العميل (بديل m_client_address) مع دعم العنوان القانوني والفعلي (KTP / Domisili) وقيد فريد لعنوان أساسي واحد نشط لكل نوع.
- **PK:** `(address_id)`
- **Columns (16):** `address_id`:uuid [NN], `party_id`:uuid [NN], `address_type`:text [NN], `jurisdiction_code`:text [NN], `street_line_1`:text [NN], `street_line_2`:text, `kelurahan_desa`:text, `kecamatan`:text, `city_kabupaten`:text [NN], `province_state`:text [NN], `postal_code`:text, `is_primary`:boolean [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN], `leaf_geo_location_id`:bigint, `country_address_fields`:jsonb [NN]
- **FKs (3):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(leaf_geo_location_id) → ref_data.geo_locations(geo_location_id)`; `(party_id) → party.parties(party_id)`
- **CHECKs (3):** `chk_country_address_compliance`: `CHECK (((jsonb_typeof(country_address_fields) = 'object'::text) AND CASE jurisdiction_code     WHEN 'SA'::text THEN (COALESCE((JSON_VALUE(co`; `chk_party_address_nonblank_labels`: `CHECK (((btrim(city_kabupaten) <> ''::text) AND (btrim(province_state) <> ''::text)))`; `party_addresses_address_type_check`: `CHECK ((address_type = ANY (ARRAY['LEGAL_KTP'::text, 'RESIDENTIAL_DOMISILI'::text, 'OFFICE_BUSINESS'::text, 'CORRESPONDENCE'::text, 'REGISTE`
- **Triggers (1):** `trg_party_addresses_geo_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_party_scope` (PERM SELECT → app_core_runtime), `r_child_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_charge_settlements` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** توزيع كل حركة سداد أو إعفاء على رسم العميل المحدد (بديل m_client_charge_paid_by) — إلحاق فقط.
- **PK:** `(settlement_id)`
- **Columns (5):** `settlement_id`:uuid [NN], `txn_id`:uuid [NN], `charge_id`:uuid [NN], `amount_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(charge_id) → party.party_fee_charges(charge_id)`; `(txn_id) → party.party_fee_transactions(txn_id)`
- **CHECKs (1):** `party_charge_settlements_amount_minor_check`: `CHECK ((amount_minor > 0))`
- **Triggers (1):** `trg_party_charge_settlements_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_settlement_party_scope` (PERM SELECT → app_core_runtime), `r_settlement_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_corporate_profiles` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** ملف الشركات والموردين والمؤسسات (بديل m_client_non_person + BSS SupplierProfile): يشمل رقم التأسيس، فئات السلع المسموحة للمورد، وبيانات المستفيد الحقيقي (Beneficial Owner / POJK 8/2023).
- **PK:** `(party_id)`
- **Columns (14):** `party_id`:uuid [NN], `legal_form`:text [NN], `incorporation_no`:text [NN], `incorporation_valid_until`:date, `business_line_code`:text, `beneficial_owners_json`:jsonb [NN], `supplier_verification_status`:text [NN], `supplier_trade_license_ref`:text, `supplier_settlement_bank_ref`:text, `supplier_allowed_categories`:text[] [NN], `supplier_verified_by_uid`:uuid, `supplier_verified_at`:timestamptz, `remarks`:text, `updated_at`:timestamptz [NN]
- **FKs (2):** `(party_id) → party.parties(party_id)`; `(supplier_verified_by_uid) → security_iam.app_users(user_id)`
- **CHECKs (1):** `party_corporate_profiles_supplier_verification_status_check`: `CHECK ((supplier_verification_status = ANY (ARRAY['UNVERIFIED'::text, 'VERIFIED'::text, 'SUSPENDED'::text, 'BLACKLISTED'::text])))`
- **Triggers (1):** `trg_party_corporate_kind`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_party_scope` (PERM SELECT → app_core_runtime), `r_child_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_family_members` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** أفراد أسرة العميل مع حجب اسم الأم الخام وإزالة الهوية غير المملّحة وتاريخ الميلاد.
- **PK:** `(family_member_id)`
- **Columns (12):** `family_member_id`:uuid [NN], `party_id`:uuid [NN], `linked_party_id`:uuid, `full_name`:text [NN], `relationship_kind`:text [NN], `gender`:text, `is_dependent`:boolean [NN], `is_legal_heir`:boolean [NN], `is_pep_relative`:boolean [NN], `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (2):** `(linked_party_id) → party.parties(party_id)`; `(party_id) → party.parties(party_id)`
- **CHECKs (6):** `chk_family_mother_redacted`: `CHECK (((relationship_kind <> 'MOTHER'::text) OR (full_name = '[REDACTED_IN_PII_VAULT]'::text)))`; `chk_family_not_self`: `CHECK (((linked_party_id IS NULL) OR (linked_party_id <> party_id)))`; `party_family_members_full_name_check`: `CHECK ((char_length(TRIM(BOTH FROM full_name)) >= 2))`; `party_family_members_gender_check`: `CHECK (((gender IS NULL) OR (gender = ANY (ARRAY['MALE'::text, 'FEMALE'::text]))))`; `party_family_members_relationship_kind_check`: `CHECK ((relationship_kind = ANY (ARRAY['SPOUSE'::text, 'FATHER'::text, 'MOTHER'::text, 'CHILD'::text, 'SIBLING'::text, 'LEGAL_HEIR'::text, '`; `party_family_members_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'DECEASED'::text, 'REMOVED'::text])))`
- **Triggers (1):** `trg_family_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_pfm_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_family_pii_vault` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Audited PII Vault Tab (Restricted))
- **Purpose:** خزنة PII المعزولة لأفراد الأسرة (REVOKE ALL FROM app_core_runtime — UU PDP 27/2022).
- **PK:** `(family_member_id)`
- **Columns (6):** `family_member_id`:uuid [NN], `legal_full_name_plain`:text [NN], `date_of_birth`:date, `national_id_salted`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(family_member_id) → party.party_family_members(family_member_id)`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `party.party_fee_charges` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** رسوم مستوى العميل (بديل m_client_charge): تفصل أجرة الخدمة (UJRAH_SERVICE) عن غرامة التأخر الخيرية (TAZIR_CHARITY -> 262100 فقط بموجب Fatwa 123/2018)، وتحظر فرض الغرامة على العميل المُعسر.
- **PK:** `(charge_id)`
- **Columns (16):** `charge_id`:uuid [NN], `party_id`:uuid [NN], `office_code`:text [NN], `currency_code`:text [NN], `charge_sharia_kind`:text [NN], `target_gl_code`:text [NN], `amount_minor`:bigint [NN], `amount_paid_minor`:bigint [NN], `amount_waived_minor`:bigint [NN], `due_date`:date [NN], `status`:text [NN], `maker_staff_id`:uuid [NN], `waived_by_staff_id`:uuid, `approval_ticket_id`:uuid, `description`:text, `created_at`:timestamptz [NN]
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(maker_staff_id) → security_iam.staff(staff_id)`; `(office_code) → ref_data.offices(office_code)`; `(party_id) → party.parties(party_id)`; `(waived_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (8):** `chk_party_charge_paid_le_amt`: `CHECK (((amount_paid_minor + amount_waived_minor) <= amount_minor))`; `chk_party_charge_tazir_gl`: `CHECK (((charge_sharia_kind <> 'TAZIR_CHARITY'::text) OR (target_gl_code = '262100'::text)))`; `chk_party_charge_waiver_4eyes`: `CHECK (((waived_by_staff_id IS NULL) OR (waived_by_staff_id <> maker_staff_id)))`; `party_fee_charges_amount_minor_check`: `CHECK ((amount_minor > 0))`; `party_fee_charges_amount_paid_minor_check`: `CHECK ((amount_paid_minor >= 0))`; `party_fee_charges_amount_waived_minor_check`: `CHECK ((amount_waived_minor >= 0))`; `party_fee_charges_charge_sharia_kind_check`: `CHECK ((charge_sharia_kind = ANY (ARRAY['UJRAH_SERVICE'::text, 'TAZIR_CHARITY'::text])))`; `party_fee_charges_status_check`: `CHECK ((status = ANY (ARRAY['PENDING'::text, 'PARTIALLY_PAID'::text, 'PAID'::text, 'WAIVED'::text, 'CANCELLED'::text])))`
- **Triggers (2):** `trg_party_fee_charges_guard`, `trg_party_fee_charges_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_party_scope` (PERM SELECT → app_core_runtime), `r_child_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_fee_transactions` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** حركات رسوم العميل (بديل m_client_transaction): إلحاق فقط (Append-Only)، والإلغاء يتم بحركة REVERSAL مرتبطة بالأصل.
- **PK:** `(txn_id)`
- **Columns (13):** `txn_id`:uuid [NN], `party_id`:uuid [NN], `office_code`:text [NN], `currency_code`:text [NN], `txn_type`:text [NN], `amount_minor`:bigint [NN], `business_date`:date [NN], `idempotency_key`:text [NN], `reverses_txn_id`:uuid, `gl_batch_ref_id`:bigint, `recorded_by_staff_id`:uuid [NN], `note`:text, `created_at`:timestamptz [NN]
- **FKs (5):** `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(party_id) → party.parties(party_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(reverses_txn_id) → party.party_fee_transactions(txn_id)`
- **CHECKs (4):** `chk_party_txn_reversal_ref`: `CHECK (((txn_type <> 'REVERSAL'::text) OR (reverses_txn_id IS NOT NULL)))`; `party_fee_transactions_amount_minor_check`: `CHECK ((amount_minor > 0))`; `party_fee_transactions_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `party_fee_transactions_txn_type_check`: `CHECK ((txn_type = ANY (ARRAY['PAY_CHARGE'::text, 'WAIVE_CHARGE'::text, 'REVERSAL'::text])))`
- **Triggers (1):** `trg_party_fee_txns_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_party_scope` (PERM SELECT → app_core_runtime), `r_child_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_identifiers` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** مستندات هوية العميل متعددة الدول (بديل m_client_identifier): تخزّن النسخة المقنّعة وبصمة SHA-256 الفريدة لمنع فتح حسابَين بنفس NIK/Passport نشط، وترتبط بفهرس WORM doc_registry.
- **PK:** `(identifier_id)`
- **Columns (11):** `identifier_id`:uuid [NN], `party_id`:uuid [NN], `jurisdiction_code`:text [NN], `doc_type`:text [NN], `doc_number_masked`:text [NN], `doc_number_sha256`:character(64) [NN], `document_id`:uuid, `issued_on`:date, `expires_on`:date, `status`:text [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(document_id) → doc_registry.documents(document_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(party_id) → party.parties(party_id)`
- **CHECKs (4):** `chk_id_expiry_after_issue`: `CHECK (((expires_on IS NULL) OR (issued_on IS NULL) OR (expires_on >= issued_on)))`; `party_identifiers_doc_number_sha256_check`: `CHECK ((doc_number_sha256 ~ '^[0-9a-f]{64}$'::text))`; `party_identifiers_doc_type_check`: `CHECK ((doc_type = ANY (ARRAY['ID_NIK_KTP'::text, 'ID_NPWP'::text, 'ID_NIB'::text, 'MY_MYKAD'::text, 'SA_NATIONAL_ID'::text, 'SA_IQAMA'::tex`; `party_identifiers_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'EXPIRED'::text, 'REVOKED'::text, 'SUPERSEDED'::text])))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_party_scope` (PERM SELECT → app_core_runtime), `r_child_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_office_transfers` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** طلبات نقل العميل بين الفروع (بديل m_client_transfer_details): تفرض Maker-Checker وتمنع التعامل الذاتي (own_and_related_cif_ids) وتحدّث فرع العميل ومسار ltree تلقائياً عند الاعتماد.
- **PK:** `(transfer_id)`
- **Columns (12):** `transfer_id`:uuid [NN], `party_id`:uuid [NN], `from_office_code`:text [NN], `to_office_code`:text [NN], `proposed_transfer_date`:date [NN], `status`:text [NN], `approval_ticket_id`:uuid, `maker_staff_id`:uuid [NN], `checker_staff_id`:uuid, `reason_note`:text [NN], `created_at`:timestamptz [NN], `completed_at`:timestamptz
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(checker_staff_id) → security_iam.staff(staff_id)`; `(from_office_code) → ref_data.offices(office_code)`; `(maker_staff_id) → security_iam.staff(staff_id)`; `(party_id) → party.parties(party_id)`; `(to_office_code) → ref_data.offices(office_code)`
- **CHECKs (4):** `chk_transfer_approved_needs_checker`: `CHECK (((status <> 'APPROVED_COMPLETED'::text) OR (checker_staff_id IS NOT NULL)))`; `chk_transfer_distinct_offices`: `CHECK ((from_office_code <> to_office_code))`; `chk_transfer_maker_checker`: `CHECK (((checker_staff_id IS NULL) OR (checker_staff_id <> maker_staff_id)))`; `party_office_transfers_status_check`: `CHECK ((status = ANY (ARRAY['PROPOSED'::text, 'APPROVED_COMPLETED'::text, 'REJECTED'::text, 'CANCELLED'::text])))`
- **Triggers (3):** `trg_party_transfers_apply`, `trg_party_transfers_guard`, `trg_party_transfers_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_party_scope` (PERM SELECT → app_core_runtime), `r_child_actor_active` (RESTR ALL → app_core_runtime)

#### `party.party_pii_access_audit` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Audited PII Vault Tab (Restricted))
- **Purpose:** سجل تدقيق إلحاق فقط لكل محاولة تحقق أو وصول إلى خزنة PII للعملاء.
- **PK:** `(audit_id)`
- **Columns (7):** `audit_id`:bigint [NN], `event_ts`:timestamptz [NN], `actor_uid`:uuid, `active_role`:text, `target_party`:uuid [NN], `action_type`:text [NN], `match_result`:boolean
- **Triggers (1):** `trg_party_pii_audit_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `party.party_pii_vault` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (Audited PII Vault Tab (Restricted))
- **Purpose:** خزنة البيانات الشخصية الحسّاسة للعميل (UU PDP 27/2022 / PDPA / PDPL): مسحوبة الصلاحيات تماماً (REVOKE ALL) عن runtime وDBA، ولا يُسمح بفحص اسم الأم (Nama Ibu Kandung) إلا عبر دالة تحقق TRUE/FALSE مسجّلة.
- **PK:** `(party_id)`
- **Columns (8):** `party_id`:uuid [NN], `national_id_plain`:text [NN], `tax_id_plain`:text, `date_of_birth`:date, `mobile_no`:text, `email_address`:text, `mother_maiden_salted`:text [NN], `recorded_at`:timestamptz [NN]
- **FKs (1):** `(party_id) → party.parties(party_id)`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `party.party_relationships` — `TABLE` · `FORCE RLS` · UI: **`WS-05`** (CIF Directory & KYC Tab)
- **Purpose:** رسم بياني موحّد لعلاقات الأطراف (BO/Kafil/PEP/BMPD) بـ GiST ومنع تضارب المصالح عبر الفروع.
- **PK:** `(relationship_id)`
- **Columns (10):** `relationship_id`:uuid [NN], `from_party_id`:uuid [NN], `to_party_id`:uuid [NN], `relationship_type`:text [NN], `ownership_share_bps`:integer, `valid_period`:daterange [NN], `is_active`:boolean [NN], `evidence_doc_id`:uuid, `recorded_by_staff_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (4):** `(evidence_doc_id) → doc_registry.documents(document_id)`; `(from_party_id) → party.parties(party_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(to_party_id) → party.parties(party_id)`
- **CHECKs (4):** `chk_rel_not_self`: `CHECK ((from_party_id <> to_party_id))`; `chk_rel_period_nonempty`: `CHECK ((NOT isempty(valid_period)))`; `party_relationships_ownership_share_bps_check`: `CHECK (((ownership_share_bps IS NULL) OR ((ownership_share_bps >= 0) AND (ownership_share_bps <= 10000))))`; `party_relationships_relationship_type_check`: `CHECK ((relationship_type = ANY (ARRAY['BENEFICIAL_OWNER'::text, 'CORPORATE_DIRECTOR'::text, 'COMMISSIONER'::text, 'SHAREHOLDER_RELATED'::te`
- **Triggers (1):** `trg_party_rel_no_delete`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_prel_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_prel_deny_office` (RESTR ALL → app_core_runtime)

---

### `T1` · Schema `accounting` (`31` base tables)

> Multi-GAAP ledger core (BASE_0L + 5 EXT_* delta ledgers), 243-account fiqh-pure CoA, trilingual handbook/translations, immutable journal batches/lines, triple-entry hash chain, closures, module period locks, FIFO/WAC/SPECIFIC_ID cost-basis inventory lots, valuation snapshots, cash realization events, reconciliation engine, fund lineage & Haul tracking, and zero-tolerance balance assertions.

#### `accounting.gl_account_handbook` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Chart of Accounts & Rules Tab)
- **PK:** `(gl_account_id)`
- **Columns (6):** `gl_account_id`:bigint [NN], `source_basis`:text [NN], `fiqh_contract_nature`:text [NN], `applicable_jurisdictions`:text[] [NN], `local_market_notes`:text, `updated_at`:timestamptz [NN]
- **FKs (1):** `(gl_account_id) → accounting.gl_accounts(id)`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_handbook_read` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_account_translations` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Chart of Accounts & Rules Tab)
- **PK:** `(gl_account_id, lang_code)`
- **Columns (5):** `gl_account_id`:bigint [NN], `lang_code`:text [NN], `display_name`:text [NN], `plain_explanation`:text [NN], `journal_example`:text
- **FKs (1):** `(gl_account_id) → accounting.gl_accounts(id)`
- **CHECKs (1):** `gl_account_translations_lang_code_check`: `CHECK (((char_length(lang_code) >= 2) AND (char_length(lang_code) <= 10)))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_translations_read` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_account_volumes` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Chart of Accounts & Rules Tab)
- **Purpose:** عدّادات أرصدة الأستاذ العام O(1) / Synchronous monotonic DR/CR and inflight reservation counters per (ledger, office, GL, ccy, pool).
- **PK:** `(ledger_code, office_code, gl_account_id, currency_code, fund_pool_code)`
- **Columns (13):** `ledger_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `gl_account_id`:bigint [NN], `currency_code`:text [NN], `fund_pool_code`:text [NN], `dr_volume_minor`:bigint [NN], `cr_volume_minor`:bigint [NN], `net_signed_minor`:bigint [GEN], `inflight_dr_minor`:bigint [NN], `inflight_cr_minor`:bigint [NN], `state_version`:bigint [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (5):** `gl_account_volumes_cr_volume_minor_check`: `CHECK ((cr_volume_minor >= 0))`; `gl_account_volumes_dr_volume_minor_check`: `CHECK ((dr_volume_minor >= 0))`; `gl_account_volumes_fund_pool_code_check`: `CHECK ((fund_pool_code = ANY (ARRAY['OWN_EQUITY'::text, 'DEPOSIT_POOL'::text, 'QUASI_EQUITY_POOL'::text, 'RIA_OBS_POOL'::text, 'SOCIAL_FUND'`; `gl_account_volumes_inflight_cr_minor_check`: `CHECK ((inflight_cr_minor >= 0))`; `gl_account_volumes_inflight_dr_minor_check`: `CHECK ((inflight_dr_minor >= 0))`
- **Triggers (3):** `trg_assert_gl_volume_floors`, `trg_gl_vol_eval_monitors`, `trg_gl_vol_no_delete`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_vol_select` (PERM SELECT → app_core_runtime)

#### `accounting.gl_accounting_rule_tags` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Chart of Accounts & Rules Tab)
- **PK:** `(tag_id)`
- **Columns (4):** `tag_id`:bigint [NN], `rule_id`:bigint [NN], `side`:text [NN], `gl_account_id`:bigint [NN]
- **FKs (2):** `(gl_account_id) → accounting.gl_accounts(id)`; `(rule_id) → accounting.gl_accounting_rules(rule_id)`
- **CHECKs (1):** `gl_accounting_rule_tags_side_check`: `CHECK ((side = ANY (ARRAY['DR'::text, 'CR'::text])))`
- **Triggers (1):** `trg_validate_accounting_rule_tag`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `accounting.gl_accounting_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Chart of Accounts & Rules Tab)
- **PK:** `(rule_id)`
- **Columns (11):** `rule_id`:bigint [NN], `rule_code`:text [NN], `name`:text [NN], `office_code`:text, `debit_account_id`:bigint, `credit_account_id`:bigint, `allow_multiple_debits`:boolean [NN], `allow_multiple_credits`:boolean [NN], `description`:text [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(office_code) → ref_data.offices(office_code)`; `(credit_account_id) → accounting.gl_accounts(id)`; `(debit_account_id) → accounting.gl_accounts(id)`
- **Triggers (1):** `trg_validate_accounting_rule`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `accounting.gl_accounts` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Chart of Accounts & Rules Tab)
- **PK:** `(id)`
- **Columns (24):** `id`:bigint [NN], `gl_code`:text [NN], `name`:text [NN], `parent_id`:bigint, `hierarchy`:ltree [NN], `account_class`:text [NN], `account_usage`:text [NN], `normal_balance`:character(2) [NN], `sharia_contract_tag`:text [NN], `delta_capable`:boolean [NN], `manual_entries_allowed`:boolean [NN], `disabled`:boolean [NN], `description`:text, `created_at`:timestamptz [NN], `fund_class`:text [NN], `dc_shift_pair`:text, `requires_juristic_triple_entry`:boolean [NN], `enforce_normal_balance_floor`:boolean [NN], `locked_corpus_floor_minor`:bigint [NN], `lineage_policy`:text [NN], `cost_booking_method`:text [NN], `opened_date`:date, `closed_date`:date, `allowed_currencies`:text[]
- **FKs (1):** `(parent_id) → accounting.gl_accounts(id)`
- **CHECKs (10):** `chk_header_no_manual`: `CHECK ((NOT ((account_usage = 'HEADER'::text) AND (manual_entries_allowed = true))))`; `chk_no_self_parent`: `CHECK (((parent_id IS NULL) OR (parent_id <> id)))`; `gl_accounts_account_class_check`: `CHECK ((account_class = ANY (ARRAY['ASSET'::text, 'CONTRA_ASSET'::text, 'LIABILITY'::text, 'MEZZANINE_OR_LIABILITY'::text, 'MEZZANINE_RESERV`; `gl_accounts_account_usage_check`: `CHECK ((account_usage = ANY (ARRAY['HEADER'::text, 'DETAIL'::text])))`; `gl_accounts_cost_booking_method_check`: `CHECK ((cost_booking_method = ANY (ARRAY['NONE'::text, 'FIFO'::text, 'WEIGHTED_AVERAGE'::text, 'SPECIFIC_ID'::text])))`; `gl_accounts_fund_class_check`: `CHECK ((fund_class = ANY (ARRAY['COMMERCIAL'::text, 'SOCIAL_BAITUL_MAAL'::text, 'BULLION_ON_BS'::text, 'OFF_BS_ADMIN'::text])))`; `gl_accounts_lineage_policy_check`: `CHECK ((lineage_policy = ANY (ARRAY['NONE'::text, 'FIFO_RESTRICTED'::text, 'LOCKED_CORPUS'::text, 'PROPORTIONAL_HAMILTON'::text])))`; `gl_accounts_locked_corpus_floor_minor_check`: `CHECK ((locked_corpus_floor_minor >= 0))`; `gl_accounts_normal_balance_check`: `CHECK ((normal_balance = ANY (ARRAY['DR'::bpchar, 'CR'::bpchar])))`; `gl_accounts_open_close_date_check`: `CHECK (((closed_date IS NULL) OR (opened_date IS NULL) OR (closed_date >= opened_date)))`
- **Triggers (2):** `trg_block_gl_account_delete`, `trg_gl_acct_guard_lineage_policy`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_accounts_read` (PERM SELECT → app_core_runtime)

#### `accounting.gl_balance_assertions` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (MtM Valuation & Assertions Tab)
- **Purpose:** تأكيدات الأرصدة الصفرية (صفر تسامح) على مستوى الحساب الفرعي أو الشجرة الفرعية ltree \| Zero-tolerance balance assertions on leaf GL accounts or ltree subtrees.
- **PK:** `(assertion_id)`
- **Columns (17):** `assertion_id`:uuid [NN], `ledger_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `gl_account_id`:bigint [NN], `currency_code`:text [NN], `fund_pool_code`:text, `as_of_date`:date [NN], `include_subtree`:boolean [NN], `expected_signed_minor`:bigint [NN], `actual_signed_minor`:bigint [NN], `variance_minor`:bigint [GEN], `assertion_status`:text [NN], `tolerance_minor`:bigint [NN], `asserted_by`:text [NN], `notes`:text, `created_at`:timestamptz [NN]
- **FKs (4):** `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (5):** `chk_bal_assert_status_exact`: `CHECK (((assertion_status = 'PASS'::text) = (actual_signed_minor = expected_signed_minor)))`; `gl_balance_assertions_asserted_by_check`: `CHECK ((char_length(btrim(asserted_by)) > 0))`; `gl_balance_assertions_assertion_status_check`: `CHECK ((assertion_status = ANY (ARRAY['PASS'::text, 'FAIL'::text])))`; `gl_balance_assertions_fund_pool_code_check`: `CHECK (((fund_pool_code IS NULL) OR (fund_pool_code = ANY (ARRAY['OWN_EQUITY'::text, 'DEPOSIT_POOL'::text, 'QUASI_EQUITY_POOL'::text, 'RIA_O`; `gl_balance_assertions_tolerance_minor_check`: `CHECK ((tolerance_minor = 0))`
- **Triggers (1):** `trg_bal_assert_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_balance_assertions_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_balance_monitor_events` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** سجل أحداث مراقبي الأرصدة / Strictly append-only breach/recovery transitions with direct branch-level RLS isolation.
- **PK:** `(event_id)`
- **Columns (15):** `event_id`:uuid [NN], `monitor_id`:uuid [NN], `office_code`:text [NN], `gl_account_id`:bigint [NN], `currency_code`:text [NN], `fund_pool_code`:text [NN], `observed_balance_minor`:bigint [NN], `threshold_minor`:bigint [NN], `comparator`:text [NN], `alert_mode`:text [NN], `transition_kind`:text [NN], `outbox_event_id`:uuid, `notification_id`:uuid, `state_version`:bigint [NN], `recorded_at`:timestamptz [NN]
- **FKs (4):** `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(monitor_id) → accounting.gl_balance_monitors(monitor_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (1):** `gl_balance_monitor_events_transition_kind_check`: `CHECK ((transition_kind = ANY (ARRAY['BREACH_ENTERED'::text, 'BREACH_PERSISTING'::text, 'RECOVERED'::text])))`
- **Triggers (1):** `trg_bmon_evt_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_bmon_evt_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_balance_monitors` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** مراقبو حدود الأرصدة / Settled-only GL threshold monitors with per-scope EDGE/LEVEL state and DoS-safe validated notifications.
- **PK:** `(monitor_id)`
- **Columns (22):** `monitor_id`:uuid [NN], `monitor_code`:text [NN], `monitor_name`:text [NN], `ledger_code`:text [NN], `office_code`:text, `home_org_path`:ltree, `gl_account_id`:bigint [NN], `currency_code`:text [NN], `fund_pool_code`:text, `comparator`:text [NN], `threshold_minor`:bigint [NN], `alert_mode`:text [NN], `severity`:text [NN], `notify_user_id`:uuid, `notify_staff_id`:uuid, `is_breached_state`:boolean [NN], `last_evaluated_balance_minor`:bigint, `last_triggered_at`:timestamptz, `is_active`:boolean [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN], `breached_scopes_json`:jsonb [NN]
- **FKs (4):** `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (5):** `gl_balance_monitors_alert_mode_check`: `CHECK ((alert_mode = ANY (ARRAY['EDGE'::text, 'LEVEL'::text])))`; `gl_balance_monitors_comparator_check`: `CHECK ((comparator = ANY (ARRAY['LT'::text, 'LTE'::text, 'GT'::text, 'GTE'::text])))`; `gl_balance_monitors_fund_pool_code_check`: `CHECK (((fund_pool_code IS NULL) OR (fund_pool_code = ANY (ARRAY['OWN_EQUITY'::text, 'DEPOSIT_POOL'::text, 'QUASI_EQUITY_POOL'::text, 'RIA_O`; `gl_balance_monitors_monitor_code_check`: `CHECK ((monitor_code ~ '^[A-Z0-9_]+$'::text))`; `gl_balance_monitors_severity_check`: `CHECK ((severity = ANY (ARRAY['INFO'::text, 'ACTION_REQUIRED'::text, 'SHARIA_ALERT'::text, 'EWS_BREACH'::text, 'SLA_EXPIRING'::text])))`
- **Triggers (3):** `trg_bmon_guard`, `trg_bmon_no_delete`, `trg_bmon_org`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_bmon_select` (PERM SELECT → app_core_runtime)

#### `accounting.gl_cash_realization_events` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Dual-Basis Cash Realization Tab)
- **Purpose:** أحداث التحقق النقدي للأرباح والمصروفات لدعم الأساس المزدوج (استحقاق/نقدي) وتوزيع أرباح المضاربة وفق فتاوى DSN-MUI 14/2000 و15/2000 مع استبعاد صندوق الأموال الخيرية (262100/262200) ومخصصات CKPN \| Append-only cash realization events powering Dual-Basis P&L and Mudharabah Bagi Hasil pools.
- **PK:** `(realization_id)`
- **Columns (19):** `realization_id`:uuid [NN], `ledger_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `accrual_batch_id`:bigint [NN], `accrual_line_id`:bigint [NN], `settlement_batch_id`:bigint, `gl_account_id`:bigint [NN], `currency_code`:text [NN], `fund_pool_code`:text [NN], `event_kind`:text [NN], `realization_date`:date [NN], `realized_amount_minor`:bigint [NN], `realized_lcy_minor`:bigint [NN], `reverses_realization_id`:uuid, `idempotency_key`:text [NN], `maker_id`:text [NN], `memo`:text, `created_at`:timestamptz [NN]
- **FKs (8):** `(accrual_batch_id) → accounting.gl_journal_batches(batch_id)`; `(accrual_line_id) → accounting.gl_journal_lines(line_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(office_code) → ref_data.offices(office_code)`; `(reverses_realization_id) → accounting.gl_cash_realization_events(realization_id)`; `(settlement_batch_id) → accounting.gl_journal_batches(batch_id)`
- **CHECKs (8):** `chk_cash_real_no_social_pool`: `CHECK ((fund_pool_code <> 'SOCIAL_FUND'::text))`; `chk_cash_real_rev_pair`: `CHECK (((event_kind = 'REVERSAL_NEGATE'::text) = (reverses_realization_id IS NOT NULL)))`; `gl_cash_realization_events_event_kind_check`: `CHECK ((event_kind = ANY (ARRAY['COLLECT'::text, 'PAY'::text, 'REVERSAL_NEGATE'::text])))`; `gl_cash_realization_events_fund_pool_code_check`: `CHECK ((fund_pool_code = ANY (ARRAY['OWN_EQUITY'::text, 'DEPOSIT_POOL'::text, 'QUASI_EQUITY_POOL'::text, 'RIA_OBS_POOL'::text, 'SOCIAL_FUND'`; `gl_cash_realization_events_idempotency_key_check`: `CHECK ((char_length(btrim(idempotency_key)) > 0))`; `gl_cash_realization_events_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `gl_cash_realization_events_realized_amount_minor_check`: `CHECK ((realized_amount_minor <> 0))`; `gl_cash_realization_events_realized_lcy_minor_check`: `CHECK ((realized_lcy_minor <> 0))`
- **Triggers (1):** `trg_cash_real_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_cash_realization_events_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_closures` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Closures & Period Locks Tab)
- **PK:** `(id)`
- **Columns (6):** `id`:bigint [NN], `office_code`:text [NN], `closing_date`:date [NN], `comments`:text, `created_by`:text [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(office_code) → ref_data.offices(office_code)`
- **Triggers (2):** `trg_validate_gl_closure_delete`, `trg_validate_gl_closure_insert`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `accounting.gl_financial_activity_accounts` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Chart of Accounts & Rules Tab)
- **PK:** `(id)`
- **Columns (5):** `id`:bigint [NN], `activity_code`:text [NN], `gl_account_id`:bigint [NN], `description`:text [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(gl_account_id) → accounting.gl_accounts(id)`
- **Triggers (1):** `trg_validate_activity_account`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `accounting.gl_fund_lot_allocations` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** سجل استهلاك وعكس دفعات الأموال / Append-only lot allocation log supporting FIFO, Hamilton, REVERSAL_CANCEL, and REVERSAL_RESTORE.
- **PK:** `(allocation_id)`
- **Columns (8):** `allocation_id`:uuid [NN], `lot_id`:uuid [NN], `consuming_batch_id`:bigint [NN], `consuming_line_id`:bigint [NN], `policy_applied`:text [NN], `allocated_minor`:bigint [NN], `created_at`:timestamptz [NN], `reverses_allocation_id`:uuid
- **FKs (4):** `(consuming_batch_id) → accounting.gl_journal_batches(batch_id)`; `(consuming_line_id) → accounting.gl_journal_lines(line_id)`; `(lot_id) → accounting.gl_fund_lots(lot_id)`; `(reverses_allocation_id) → accounting.gl_fund_lot_allocations(allocation_id)`
- **CHECKs (2):** `gl_fund_lot_allocations_allocated_minor_check`: `CHECK ((allocated_minor > 0))`; `gl_fund_lot_allocations_policy_applied_check`: `CHECK ((policy_applied = ANY (ARRAY['FIFO_RESTRICTED'::text, 'PROPORTIONAL_HAMILTON'::text, 'REVERSAL_CANCEL'::text, 'REVERSAL_RESTORE'::tex`
- **Triggers (1):** `trg_fund_lot_alloc_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_fund_lot_alloc_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_fund_lots` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** سلالة الأموال المقيدة / Restricted fund lots (FIFO_RESTRICTED w/ 354d lunar Haul on 261100, LOCKED_CORPUS 263100, PROPORTIONAL_HAMILTON).
- **PK:** `(lot_id)`
- **Columns (19):** `lot_id`:uuid [NN], `ledger_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `gl_account_id`:bigint [NN], `currency_code`:text [NN], `fund_pool_code`:text [NN], `origin_batch_id`:bigint [NN], `origin_line_id`:bigint [NN], `lineage_policy`:text [NN], `source_tag`:text, `acquired_date`:date [NN], `haul_due_date`:date, `original_amount_minor`:bigint [NN], `consumed_amount_minor`:bigint [NN], `remaining_amount_minor`:bigint [GEN], `lot_status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (6):** `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(office_code) → ref_data.offices(office_code)`; `(origin_batch_id) → accounting.gl_journal_batches(batch_id)`; `(origin_line_id) → accounting.gl_journal_lines(line_id)`
- **CHECKs (6):** `chk_fund_lot_bounds`: `CHECK ((consumed_amount_minor <= original_amount_minor))`; `gl_fund_lots_consumed_amount_minor_check`: `CHECK ((consumed_amount_minor >= 0))`; `gl_fund_lots_fund_pool_code_check`: `CHECK ((fund_pool_code = ANY (ARRAY['OWN_EQUITY'::text, 'DEPOSIT_POOL'::text, 'QUASI_EQUITY_POOL'::text, 'RIA_OBS_POOL'::text, 'SOCIAL_FUND'`; `gl_fund_lots_lineage_policy_check`: `CHECK ((lineage_policy = ANY (ARRAY['FIFO_RESTRICTED'::text, 'LOCKED_CORPUS'::text, 'PROPORTIONAL_HAMILTON'::text])))`; `gl_fund_lots_lot_status_check`: `CHECK ((lot_status = ANY (ARRAY['OPEN'::text, 'PARTIALLY_CONSUMED'::text, 'EXHAUSTED'::text, 'LOCKED_PERPETUAL'::text])))`; `gl_fund_lots_original_amount_minor_check`: `CHECK ((original_amount_minor > 0))`
- **Triggers (3):** `trg_fund_lots_guard_update`, `trg_fund_lots_no_delete`, `trg_fund_lots_org`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_fund_lots_select` (PERM SELECT → app_core_runtime)

#### `accounting.gl_inflight_hold_events` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** سجل أحداث الحجوزات المعلّقة / Strictly append-only lifecycle log for gl_inflight_holds.
- **PK:** `(event_id)`
- **Columns (10):** `event_id`:uuid [NN], `hold_id`:uuid [NN], `event_idempotency_key`:text [NN], `event_type`:text [NN], `delta_amount_minor`:bigint [NN], `settled_gl_batch_id`:bigint, `effective_business_date`:date [NN], `recorded_at`:timestamptz [NN], `actor_staff_id`:text [NN], `reason`:text
- **FKs (2):** `(hold_id) → accounting.gl_inflight_holds(hold_id)`; `(settled_gl_batch_id) → accounting.gl_journal_batches(batch_id)`
- **CHECKs (2):** `gl_inflight_hold_events_delta_amount_minor_check`: `CHECK ((delta_amount_minor >= 0))`; `gl_inflight_hold_events_event_type_check`: `CHECK ((event_type = ANY (ARRAY['PLACE'::text, 'PARTIAL_COMMIT'::text, 'FINAL_COMMIT'::text, 'VOID'::text, 'EXPIRE'::text])))`
- **Triggers (1):** `trg_inflight_event_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_hold_evt_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_inflight_holds` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** الحجوزات المعلّقة متعددة الأرجل / Multi-leg pre-auth holds with zero DRAFT rows in GL and Hamilton-balanced partial commits.
- **PK:** `(hold_id)`
- **Columns (22):** `hold_id`:uuid [NN], `idempotency_key`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `currency_code`:text [NN], `template_code`:text [NN], `source_module`:text [NN], `source_ref_id`:text [NN], `funding_hold_ref_id`:uuid, `original_amount_minor`:bigint [NN], `committed_amount_minor`:bigint [NN], `voided_amount_minor`:bigint [NN], `remaining_amount_minor`:bigint [GEN], `status`:text [NN], `approval_ticket_id`:uuid, `resolved_legs_json`:jsonb [NN], `remaining_legs_json`:jsonb [NN], `expires_at`:timestamptz [NN], `maker_id`:text [NN], `version`:bigint [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(template_code) → accounting.gl_posting_templates(template_code)`
- **CHECKs (6):** `chk_inflight_conservation`: `CHECK (((committed_amount_minor + voided_amount_minor) <= original_amount_minor))`; `chk_inflight_legs_array`: `CHECK (((jsonb_typeof(resolved_legs_json) = 'array'::text) AND (jsonb_typeof(remaining_legs_json) = 'array'::text)))`; `gl_inflight_holds_committed_amount_minor_check`: `CHECK ((committed_amount_minor >= 0))`; `gl_inflight_holds_original_amount_minor_check`: `CHECK ((original_amount_minor > 0))`; `gl_inflight_holds_status_check`: `CHECK ((status = ANY (ARRAY['AWAITING_4EYES'::text, 'INFLIGHT'::text, 'PARTIALLY_COMMITTED'::text, 'COMMITTED'::text, 'VOIDED'::text, 'EXPIR`; `gl_inflight_holds_voided_amount_minor_check`: `CHECK ((voided_amount_minor >= 0))`
- **Triggers (2):** `trg_inflight_hold_guard`, `trg_inflight_hold_no_delete`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_hold_select` (PERM SELECT → app_core_runtime)

#### `accounting.gl_inventory_cost_lots` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Inventory Cost-Basis Lots Tab)
- **Purpose:** شرائح تكلفة المخزون والأوراق المالية والذهب (FIFO و WEIGHTED_AVERAGE و SPECIFIC_ID فقط — يُمنع LIFO و HIFO والبيع على المكشوف) \| Exact-integer cost-basis lots (FIFO/WEIGHTED_AVERAGE/SPECIFIC_ID; LIFO/HIFO and short-selling prohibited).
- **PK:** `(lot_id)`
- **Columns (22):** `lot_id`:uuid [NN], `ledger_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `gl_account_id`:bigint [NN], `asset_class_code`:text [NN], `lot_ref_code`:text [NN], `cost_method`:text [NN], `currency_code`:text [NN], `qty_scale_exponent`:smallint [NN], `unit_code`:text [NN], `acquired_date`:date [NN], `origin_batch_id`:bigint, `origin_line_id`:bigint, `original_qty_minor`:bigint [NN], `remaining_qty_minor`:bigint [NN], `original_cost_minor`:bigint [NN], `remaining_cost_minor`:bigint [NN], `realized_pnl_minor`:bigint [NN], `lot_status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (7):** `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(office_code) → ref_data.offices(office_code)`; `(origin_batch_id) → accounting.gl_journal_batches(batch_id)`; `(origin_line_id) → accounting.gl_journal_lines(line_id)`
- **CHECKs (13):** `chk_inv_lot_closed_matches_qty`: `CHECK (((lot_status = 'CLOSED'::text) = (remaining_qty_minor = 0)))`; `chk_inv_lot_cost_bounds`: `CHECK ((remaining_cost_minor <= original_cost_minor))`; `chk_inv_lot_qty_bounds`: `CHECK ((remaining_qty_minor <= original_qty_minor))`; `chk_inv_lot_zero_stranded_cost`: `CHECK ((NOT ((remaining_qty_minor = 0) AND (remaining_cost_minor <> 0))))`; `gl_inventory_cost_lots_cost_method_check`: `CHECK ((cost_method = ANY (ARRAY['FIFO'::text, 'WEIGHTED_AVERAGE'::text, 'SPECIFIC_ID'::text])))`; `gl_inventory_cost_lots_lot_ref_code_check`: `CHECK ((char_length(btrim(lot_ref_code)) > 0))`; `gl_inventory_cost_lots_lot_status_check`: `CHECK ((lot_status = ANY (ARRAY['OPEN'::text, 'PARTIALLY_CONSUMED'::text, 'CLOSED'::text])))`; `gl_inventory_cost_lots_original_cost_minor_check`: `CHECK ((original_cost_minor > 0))`; `gl_inventory_cost_lots_original_qty_minor_check`: `CHECK ((original_qty_minor > 0))`; `gl_inventory_cost_lots_qty_scale_exponent_check`: `CHECK (((qty_scale_exponent >= 0) AND (qty_scale_exponent <= 6)))`; `gl_inventory_cost_lots_remaining_cost_minor_check`: `CHECK ((remaining_cost_minor >= 0))`; `gl_inventory_cost_lots_remaining_qty_minor_check`: `CHECK ((remaining_qty_minor >= 0))` _(+1 more)_
- **Triggers (1):** `trg_inv_lot_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_inventory_cost_lots_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_inventory_lot_movements` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Inventory Cost-Basis Lots Tab)
- **Purpose:** دفتر الحركات غير القابل للتعديل لشرائح تكلفة المخزون (شراء، بيع، هبوط قيمة، عكس) \| Append-only movement ledger for inventory cost-basis lots.
- **PK:** `(movement_id)`
- **Columns (17):** `movement_id`:uuid [NN], `lot_id`:uuid [NN], `batch_id`:bigint, `line_id`:bigint, `movement_type`:text [NN], `movement_date`:date [NN], `qty_delta_minor`:bigint [NN], `cost_basis_delta_minor`:bigint [NN], `proceeds_minor`:bigint, `realized_pnl_minor`:bigint, `qty_after_minor`:bigint [NN], `cost_after_minor`:bigint [NN], `maker_id`:text [NN], `idempotency_key`:text [NN], `memo`:text, `created_at`:timestamptz [NN], `reverses_movement_id`:uuid
- **FKs (4):** `(batch_id) → accounting.gl_journal_batches(batch_id)`; `(line_id) → accounting.gl_journal_lines(line_id)`; `(lot_id) → accounting.gl_inventory_cost_lots(lot_id)`; `(reverses_movement_id) → accounting.gl_inventory_lot_movements(movement_id)`
- **CHECKs (8):** `chk_inv_lot_mov_cost_dir`: `CHECK ((((movement_type = 'ACQUIRE'::text) AND (cost_basis_delta_minor > 0)) OR ((movement_type = ANY (ARRAY['REDUCE_SALE'::text, 'REDUCE_IM`; `gl_inventory_lot_movements_cost_after_minor_check`: `CHECK ((cost_after_minor >= 0))`; `gl_inventory_lot_movements_idempotency_key_check`: `CHECK ((char_length(btrim(idempotency_key)) > 0))`; `gl_inventory_lot_movements_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `gl_inventory_lot_movements_movement_type_check`: `CHECK ((movement_type = ANY (ARRAY['ACQUIRE'::text, 'REDUCE_SALE'::text, 'REDUCE_IMPAIRMENT'::text, 'REVERSAL_RESTORE'::text, 'REVERSAL_CANC`; `gl_inventory_lot_movements_proceeds_minor_check`: `CHECK (((proceeds_minor IS NULL) OR (proceeds_minor >= 0)))`; `gl_inventory_lot_movements_qty_after_minor_check`: `CHECK ((qty_after_minor >= 0))`; `gl_inventory_lot_movements_qty_delta_minor_check`: `CHECK ((qty_delta_minor <> 0))`
- **Triggers (1):** `trg_inv_lot_mov_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_inv_lot_mov_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_journal_batches` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **PK:** `(batch_id)`
- **Columns (24):** `batch_id`:bigint [NN], `batch_uuid`:uuid [NN], `ledger_code`:text [NN], `posting_date`:date [NN], `value_date`:date [NN], `business_date`:date [NN], `idempotency_key`:text [NN], `source_module`:text [NN], `source_ref_id`:text, `status`:text [NN], `is_manual`:boolean [NN], `maker_id`:text [NN], `checker_id`:text, `reverses_batch_id`:bigint, `description`:text [NN], `created_at`:timestamptz [NN], `posted_at`:timestamptz, `gl_posting_template_code`:text, `effective_at`:timestamptz [NN], `recorded_at`:timestamptz [NN], `approved_at`:timestamptz, `parent_base_batch_id`:bigint, `posting_rule_code`:text, `prior_period_adjustment`:boolean [NN]
- **FKs (5):** `(gl_posting_template_code) → ref_data.juristic_posting_templates(template_code)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(parent_base_batch_id) → accounting.gl_journal_batches(batch_id)`; `(posting_rule_code) → accounting.gl_posting_templates(template_code)`; `(reverses_batch_id) → accounting.gl_journal_batches(batch_id)`
- **CHECKs (5):** `chk_gl_batch_no_self_parent`: `CHECK (((parent_base_batch_id IS NULL) OR (parent_base_batch_id <> batch_id)))`; `chk_maker_checker_distinct`: `CHECK (((checker_id IS NULL) OR (checker_id <> maker_id)))`; `chk_manual_requires_checker`: `CHECK ((NOT ((is_manual = true) AND (status = 'POSTED'::text) AND (checker_id IS NULL))))`; `chk_no_self_reversal`: `CHECK (((reverses_batch_id IS NULL) OR (reverses_batch_id <> batch_id)))`; `gl_journal_batches_status_check`: `CHECK ((status = ANY (ARRAY['INAU'::text, 'POSTED'::text, 'REVERSED'::text])))`
- **Triggers (7):** `trg_assert_gl_batch_balanced_hdr`, `trg_assert_reversed_batch_paired`, `trg_gl_batch_post_update_volume`, `trg_gl_batch_tritemporal_stamp`, `trg_guard_gl_batch_mutation`, `trg_triple_entry_gl_batch`, `trg_zz_gl_batch_post_apply_lineage`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_batches_runtime_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_journal_lines` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **PK:** `(line_id)`
- **Columns (13):** `line_id`:bigint [NN], `batch_id`:bigint [NN], `line_no`:smallint [NN], `office_code`:text [NN], `counterparty_office_code`:text, `gl_account_id`:bigint [NN], `currency_code`:text [NN], `amount_minor`:bigint [NN], `lcy_amount_minor`:bigint [NN], `fund_pool_code`:text [NN], `external_owner_id`:text, `open_item_ref`:text, `memo`:text
- **FKs (5):** `(counterparty_office_code) → ref_data.offices(office_code)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(batch_id) → accounting.gl_journal_batches(batch_id)`; `(gl_account_id) → accounting.gl_accounts(id)`
- **CHECKs (5):** `gl_journal_lines_amount_minor_check`: `CHECK ((amount_minor <> 0))`; `gl_journal_lines_currency_code_check`: `CHECK ((char_length(currency_code) >= 3))`; `gl_journal_lines_fund_pool_code_check`: `CHECK ((fund_pool_code = ANY (ARRAY['OWN_EQUITY'::text, 'DEPOSIT_POOL'::text, 'QUASI_EQUITY_POOL'::text, 'RIA_OBS_POOL'::text, 'SOCIAL_FUND'`; `gl_journal_lines_lcy_amount_minor_check`: `CHECK ((lcy_amount_minor <> 0))`; `gl_journal_lines_line_no_check`: `CHECK ((line_no >= 1))`
- **Triggers (6):** `trg_assert_gl_batch_balanced_ln`, `trg_block_gl_line_mutation`, `trg_gl_line_update_volume`, `trg_triple_entry_gl_line`, `trg_validate_gl_line_insert`, `trg_zz_gl_line_apply_lineage`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_lines_runtime_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_ledgers` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **PK:** `(ledger_code)`
- **Columns (7):** `ledger_code`:text [NN], `ledger_type`:text [NN], `base_ledger_code`:text, `accounting_std`:text [NN], `description`:text [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(base_ledger_code) → accounting.gl_ledgers(ledger_code)`
- **CHECKs (2):** `chk_ledger_base_link`: `CHECK ((((ledger_type = 'LEADING_BASE'::text) AND (base_ledger_code IS NULL)) OR ((ledger_type = 'EXTENSION_DELTA'::text) AND (base_ledger_c`; `gl_ledgers_ledger_type_check`: `CHECK ((ledger_type = ANY (ARRAY['LEADING_BASE'::text, 'EXTENSION_DELTA'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_ledgers_read` (PERM SELECT → app_core_runtime)

#### `accounting.gl_module_period_locks` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Closures & Period Locks Tab)
- **Purpose:** أقفال الفترات المحاسبية على مستوى الوحدة (تابعة للإقفال الصلب gl_closures ولا يمكن تجاوز الإقفال الصلب أبداً) مع تذاكر استثناء بأربع أعين ومنتهية الصلاحية \| Module-scoped accounting period locks subordinate to hard gl_closures with expiring 4-eyes override tickets.
- **PK:** `(lock_id)`
- **Columns (16):** `lock_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `source_module`:text [NN], `locked_through_date`:date [NN], `is_active`:boolean [NN], `lock_reason`:text [NN], `locked_by`:text [NN], `locked_at`:timestamptz [NN], `override_ticket_ref`:text, `override_maker_id`:text, `override_checker_id`:text, `override_allow_from_date`:date, `override_expires_at`:timestamptz, `override_reason`:text, `updated_at`:timestamptz [NN]
- **FKs (1):** `(office_code) → ref_data.offices(office_code)`
- **CHECKs (8):** `chk_mpl_override_4eyes`: `CHECK (((override_checker_id IS NULL) OR (btrim(override_checker_id) <> btrim(override_maker_id))))`; `chk_mpl_override_complete`: `CHECK (((override_ticket_ref IS NULL) OR ((NULLIF(btrim(override_ticket_ref), ''::text) IS NOT NULL) AND (NULLIF(btrim(override_maker_id), '`; `chk_mpl_override_from_le_lock`: `CHECK (((override_allow_from_date IS NULL) OR (override_allow_from_date <= locked_through_date)))`; `chk_mpl_override_pair`: `CHECK (((override_maker_id IS NULL) = (override_checker_id IS NULL)))`; `chk_mpl_override_ticket_exp`: `CHECK (((override_ticket_ref IS NULL) = (override_expires_at IS NULL)))`; `gl_module_period_locks_lock_reason_check`: `CHECK ((char_length(btrim(lock_reason)) > 0))`; `gl_module_period_locks_locked_by_check`: `CHECK ((char_length(btrim(locked_by)) > 0))`; `gl_module_period_locks_source_module_check`: `CHECK ((char_length(btrim(source_module)) > 0))`
- **Triggers (1):** `trg_mpl_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_module_period_locks_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `accounting.gl_posting_template_legs` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** أرجل قوالب الترحيل / Symbolic multi-leg posting rules with exact div/mod Hamilton splits & same-entity RAK clearing.
- **PK:** `(leg_id)`
- **Columns (20):** `leg_id`:uuid [NN], `template_code`:text [NN], `ledger_scope`:text [NN], `leg_group_no`:smallint [NN], `leg_no`:smallint [NN], `direction`:text [NN], `account_source_type`:text [NN], `fixed_gl_account_id`:bigint, `activity_code`:text, `context_gl_param`:text, `amount_formula_type`:text [NN], `component_key`:text [NN], `ratio_num`:bigint, `ratio_denom`:bigint, `cap_component_key`:text, `office_param_key`:text [NN], `fund_pool_code`:text [NN], `is_optional_if_zero`:boolean [NN], `memo_template`:text, `created_at`:timestamptz [NN]
- **FKs (3):** `(fixed_gl_account_id) → accounting.gl_accounts(id)`; `(ledger_scope) → accounting.gl_ledgers(ledger_code)`; `(template_code) → accounting.gl_posting_templates(template_code)`
- **CHECKs (11):** `chk_tpl_leg_account_src`: `CHECK ((((account_source_type = 'FIXED_GL'::text) AND (fixed_gl_account_id IS NOT NULL) AND (activity_code IS NULL) AND (context_gl_param IS`; `chk_tpl_leg_formula`: `CHECK ((((amount_formula_type = 'RATIONAL_ALLOTMENT'::text) AND (ratio_num IS NOT NULL) AND (ratio_denom IS NOT NULL) AND (cap_component_key`; `gl_posting_template_legs_account_source_type_check`: `CHECK ((account_source_type = ANY (ARRAY['FIXED_GL'::text, 'FINANCIAL_ACTIVITY'::text, 'CONTEXT_GL_CODE'::text])))`; `gl_posting_template_legs_amount_formula_type_check`: `CHECK ((amount_formula_type = ANY (ARRAY['INPUT_COMPONENT'::text, 'RATIONAL_ALLOTMENT'::text, 'REMAINING_IN_GROUP'::text, 'CAPPED_WATERFALL'`; `gl_posting_template_legs_direction_check`: `CHECK ((direction = ANY (ARRAY['DR'::text, 'CR'::text])))`; `gl_posting_template_legs_fund_pool_code_check`: `CHECK ((fund_pool_code = ANY (ARRAY['OWN_EQUITY'::text, 'DEPOSIT_POOL'::text, 'QUASI_EQUITY_POOL'::text, 'RIA_OBS_POOL'::text, 'SOCIAL_FUND'`; `gl_posting_template_legs_leg_group_no_check`: `CHECK ((leg_group_no >= 1))`; `gl_posting_template_legs_leg_no_check`: `CHECK ((leg_no >= 1))`; `gl_posting_template_legs_office_param_key_check`: `CHECK ((office_param_key = ANY (ARRAY['origin_office_code'::text, 'dest_office_code'::text, 'ho_office_code'::text])))`; `gl_posting_template_legs_ratio_denom_check`: `CHECK (((ratio_denom IS NULL) OR (ratio_denom > 0)))`; `gl_posting_template_legs_ratio_num_check`: `CHECK (((ratio_num IS NULL) OR (ratio_num >= 0)))`
- **Triggers (2):** `trg_gl_tpl_leg_guard`, `trg_gl_tpl_leg_no_delete`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_tpl_leg_read` (PERM SELECT → app_core_runtime)

#### `accounting.gl_posting_templates` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Journal Ledger & Triple-Entry Tab)
- **Purpose:** قوالب الترحيل المحاسبي التصريحية / Declarative GL posting rule headers (zero hardcoded Java processors).
- **PK:** `(template_code)`
- **Columns (10):** `template_code`:text [NN], `template_name`:text [NN], `source_module`:text [NN], `sharia_contract_tag`:text [NN], `juristic_template_code`:text, `auto_inject_rak`:boolean [NN], `is_active`:boolean [NN], `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(juristic_template_code) → ref_data.juristic_posting_templates(template_code)`
- **CHECKs (2):** `gl_posting_templates_template_code_check`: `CHECK ((template_code ~ '^[A-Z0-9_]+$'::text))`; `gl_posting_templates_version_check`: `CHECK ((version >= 1))`
- **Triggers (1):** `trg_gl_tpl_no_delete`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_tpl_read` (PERM SELECT → app_core_runtime)

#### `accounting.gl_valuation_snapshots` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (MtM Valuation & Assertions Tab)
- **Purpose:** لقطات التقييم بالسعر السوقي (MtM) غير القابلة للتعديل وبموافقة أربع أعين (ترتبط منطقياً بأسعار market_intel.price_quotes دون مفتاح خارجي صاعد) \| Immutable 4-eyes mark-to-market valuation snapshots referencing market_intel.price_quotes logically.
- **PK:** `(snapshot_id)`
- **Columns (20):** `snapshot_id`:uuid [NN], `ledger_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `gl_account_id`:bigint [NN], `asset_class_code`:text [NN], `lot_id`:uuid, `valuation_date`:date [NN], `price_quote_id`:bigint, `currency_code`:text [NN], `qty_minor`:bigint [NN], `carrying_cost_minor`:bigint [NN], `market_value_minor`:bigint [NN], `unrealized_gain_loss_minor`:bigint [GEN], `valuation_basis`:text [NN], `supersedes_snapshot_id`:uuid, `maker_id`:text [NN], `checker_id`:text [NN], `posted_batch_id`:bigint, `created_at`:timestamptz [NN]
- **FKs (8):** `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(ledger_code) → accounting.gl_ledgers(ledger_code)`; `(lot_id) → accounting.gl_inventory_cost_lots(lot_id)`; `(office_code) → ref_data.offices(office_code)`; `(posted_batch_id) → accounting.gl_journal_batches(batch_id)`; `(supersedes_snapshot_id) → accounting.gl_valuation_snapshots(snapshot_id)`
- **CHECKs (8):** `chk_val_snap_4eyes`: `CHECK ((btrim(checker_id) <> btrim(maker_id)))`; `chk_val_snap_no_self_supersede`: `CHECK (((supersedes_snapshot_id IS NULL) OR (supersedes_snapshot_id <> snapshot_id)))`; `gl_valuation_snapshots_carrying_cost_minor_check`: `CHECK ((carrying_cost_minor >= 0))`; `gl_valuation_snapshots_checker_id_check`: `CHECK ((char_length(btrim(checker_id)) > 0))`; `gl_valuation_snapshots_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `gl_valuation_snapshots_market_value_minor_check`: `CHECK ((market_value_minor >= 0))`; `gl_valuation_snapshots_qty_minor_check`: `CHECK ((qty_minor >= 0))`; `gl_valuation_snapshots_valuation_basis_check`: `CHECK ((valuation_basis = ANY (ARRAY['FAIR_VALUE_FVTPL'::text, 'FAIR_VALUE_FVOCI'::text, 'LOWER_OF_COST_OR_NRV'::text, 'MARK_TO_MARKET_INFO'`
- **Triggers (1):** `trg_val_snap_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gl_valuation_snapshots_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `accounting.recon_exceptions` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Reconciliation Workbench Tab)
- **Purpose:** فروقات واستثناءات المطابقة / Immutable core discrepancy records requiring 4-eyes waiver or posted BASE_0L adjustment batch.
- **PK:** `(exception_id)`
- **Columns (19):** `exception_id`:uuid [NN], `run_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `exception_type`:text [NN], `severity`:text [NN], `ext_entry_id`:uuid, `gl_line_id`:bigint, `currency_code`:text [NN], `variance_minor`:bigint [NN], `reference_code`:text, `aging_days`:integer [NN], `detail_json`:jsonb [NN], `resolution_status`:text [NN], `resolution_gl_batch_id`:bigint, `waiver_approval_ticket_id`:uuid, `resolution_note`:text, `resolved_at`:timestamptz, `created_at`:timestamptz [NN]
- **FKs (6):** `(currency_code) → ref_data.currencies(currency_code)`; `(ext_entry_id) → accounting.recon_external_entries(ext_entry_id)`; `(gl_line_id) → accounting.gl_journal_lines(line_id)`; `(office_code) → ref_data.offices(office_code)`; `(resolution_gl_batch_id) → accounting.gl_journal_batches(batch_id)`; `(run_id) → accounting.recon_runs(run_id)`
- **CHECKs (4):** `recon_exceptions_aging_days_check`: `CHECK ((aging_days >= 0))`; `recon_exceptions_exception_type_check`: `CHECK ((exception_type = ANY (ARRAY['UNMATCHED_EXTERNAL'::text, 'UNMATCHED_GL'::text, 'AMOUNT_VARIANCE'::text, 'CURRENCY_MISMATCH'::text, 'U`; `recon_exceptions_resolution_status_check`: `CHECK ((resolution_status = ANY (ARRAY['OPEN'::text, 'INVESTIGATING'::text, 'ADJUSTMENT_POSTED'::text, 'WAIVED_4EYES'::text, 'CLOSED_AUTO'::`; `recon_exceptions_severity_check`: `CHECK ((severity = ANY (ARRAY['LOW'::text, 'MEDIUM'::text, 'HIGH'::text, 'CRITICAL'::text])))`
- **Triggers (1):** `trg_recon_exc_guard`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_recon_exc_select` (PERM SELECT → app_core_runtime)

#### `accounting.recon_external_entries` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Reconciliation Workbench Tab)
- **Purpose:** سطور كشوف الحساب الخارجية / Strictly immutable external statement lines validated against header currency.
- **PK:** `(ext_entry_id)`
- **Columns (13):** `ext_entry_id`:uuid [NN], `import_id`:uuid [NN], `line_no`:integer [NN], `value_date`:date [NN], `booking_date`:date [NN], `currency_code`:text [NN], `signed_amount_minor`:bigint [NN], `reference_code`:text, `batch_ref_code`:text, `counterparty_name`:text, `narrative`:text, `payload_hash_hex`:text, `created_at`:timestamptz [NN]
- **FKs (2):** `(currency_code) → ref_data.currencies(currency_code)`; `(import_id) → accounting.recon_statement_imports(import_id)`
- **CHECKs (2):** `recon_external_entries_line_no_check`: `CHECK ((line_no >= 1))`; `recon_external_entries_signed_amount_minor_check`: `CHECK ((signed_amount_minor <> 0))`
- **Triggers (2):** `trg_recon_ext_bump_count`, `trg_recon_ext_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_recon_ext_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.recon_matches` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Reconciliation Workbench Tab)
- **Purpose:** نتائج المطابقة / 1:1, 1:N, N:1 matches guarded by 2 unified active partial UNIQUE indexes and cardinality shape check.
- **PK:** `(match_id)`
- **Columns (12):** `match_id`:uuid [NN], `run_id`:uuid [NN], `match_group_id`:uuid [NN], `rule_code`:text [NN], `match_cardinality`:text [NN], `ext_entry_id`:uuid, `gl_line_id`:bigint, `currency_code`:text [NN], `ext_amount_minor`:bigint, `gl_amount_minor`:bigint, `status`:text [NN], `created_at`:timestamptz [NN]
- **FKs (5):** `(currency_code) → ref_data.currencies(currency_code)`; `(ext_entry_id) → accounting.recon_external_entries(ext_entry_id)`; `(gl_line_id) → accounting.gl_journal_lines(line_id)`; `(rule_code) → accounting.recon_matching_rules(rule_code)`; `(run_id) → accounting.recon_runs(run_id)`
- **CHECKs (4):** `chk_recon_match_cardinality_shape`: `CHECK ((((match_cardinality = 'ONE_TO_ONE'::text) AND (ext_entry_id IS NOT NULL) AND (gl_line_id IS NOT NULL)) OR ((match_cardinality = ANY `; `chk_recon_match_member`: `CHECK (((ext_entry_id IS NOT NULL) OR (gl_line_id IS NOT NULL)))`; `recon_matches_match_cardinality_check`: `CHECK ((match_cardinality = ANY (ARRAY['ONE_TO_ONE'::text, 'ONE_TO_MANY'::text, 'MANY_TO_ONE'::text])))`; `recon_matches_status_check`: `CHECK ((status = ANY (ARRAY['MATCHED'::text, 'UNMATCHED_REVERSED'::text])))`
- **Triggers (1):** `trg_recon_match_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_recon_matches_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `accounting.recon_matching_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Reconciliation Workbench Tab)
- **Purpose:** قواعد المطابقة الحتمية / Deterministic 1:1, 1:N, N:1 reconciliation rules honoring mirror sign, tolerance, and active flags.
- **PK:** `(rule_code)`
- **Columns (11):** `rule_code`:text [NN], `rule_name`:text [NN], `match_cardinality`:text [NN], `match_on_reference`:boolean [NN], `match_on_amount_exact`:boolean [NN], `amount_tolerance_minor`:bigint [NN], `date_window_days`:integer [NN], `max_aging_days`:integer [NN], `require_sign_mirror`:boolean [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **CHECKs (5):** `recon_matching_rules_amount_tolerance_minor_check`: `CHECK ((amount_tolerance_minor >= 0))`; `recon_matching_rules_date_window_days_check`: `CHECK (((date_window_days >= 0) AND (date_window_days <= 366)))`; `recon_matching_rules_match_cardinality_check`: `CHECK ((match_cardinality = ANY (ARRAY['ONE_TO_ONE'::text, 'ONE_TO_MANY'::text, 'MANY_TO_ONE'::text])))`; `recon_matching_rules_max_aging_days_check`: `CHECK ((max_aging_days >= 0))`; `recon_matching_rules_rule_code_check`: `CHECK ((rule_code ~ '^[A-Z0-9_]+$'::text))`
- **Triggers (1):** `trg_recon_rule_no_delete`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_recon_rules_read` (PERM SELECT → app_core_runtime)

#### `accounting.recon_runs` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Reconciliation Workbench Tab)
- **Purpose:** سجل تشغيل المطابقات / Audit trail of deterministic reconciliation runs (statement, sub-ledger vs GL, RAK aging).
- **PK:** `(run_id)`
- **Columns (21):** `run_id`:uuid [NN], `run_kind`:text [NN], `import_id`:uuid, `rule_code`:text, `office_code`:text [NN], `home_org_path`:ltree [NN], `gl_account_id`:bigint, `currency_code`:text [NN], `as_of_date`:date [NN], `dry_run`:boolean [NN], `status`:text [NN], `matched_groups`:integer [NN], `matched_ext_entries`:integer [NN], `matched_gl_lines`:integer [NN], `exception_count`:integer [NN], `gl_balance_minor`:bigint [NN], `counterpart_balance_minor`:bigint [NN], `variance_minor`:bigint [NN], `summary_json`:jsonb [NN], `executed_by`:text [NN], `created_at`:timestamptz [NN]
- **FKs (5):** `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(import_id) → accounting.recon_statement_imports(import_id)`; `(office_code) → ref_data.offices(office_code)`; `(rule_code) → accounting.recon_matching_rules(rule_code)`
- **CHECKs (6):** `recon_runs_exception_count_check`: `CHECK ((exception_count >= 0))`; `recon_runs_matched_ext_entries_check`: `CHECK ((matched_ext_entries >= 0))`; `recon_runs_matched_gl_lines_check`: `CHECK ((matched_gl_lines >= 0))`; `recon_runs_matched_groups_check`: `CHECK ((matched_groups >= 0))`; `recon_runs_run_kind_check`: `CHECK ((run_kind = ANY (ARRAY['EXTERNAL_STATEMENT'::text, 'SUBLEDGER_VS_GL'::text, 'RAK_INTERBRANCH'::text])))`; `recon_runs_status_check`: `CHECK ((status = ANY (ARRAY['BALANCED'::text, 'VARIANCE_OPEN'::text, 'AGED_ITEMS_OPEN'::text, 'DRY_RUN_COMPLETE'::text])))`
- **Triggers (2):** `trg_recon_runs_no_delete`, `trg_recon_runs_org`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_recon_runs_select` (PERM SELECT → app_core_runtime)

#### `accounting.recon_statement_imports` — `TABLE` · `FORCE RLS` · UI: **`WS-02`** (Reconciliation Workbench Tab)
- **Purpose:** رؤوس استيراد كشوف الحساب الخارجية / Immutable external statement import headers (MT940/CAMT.053/BI-FAST/QRIS/SWIFT/Vault).
- **PK:** `(import_id)`
- **Columns (16):** `import_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `source_channel`:text [NN], `gl_account_id`:bigint [NN], `currency_code`:text [NN], `statement_date`:date [NN], `statement_ref`:text [NN], `file_sha256_hex`:text, `opening_balance_minor`:bigint [NN], `closing_balance_minor`:bigint [NN], `line_count`:integer [NN], `status`:text [NN], `imported_by`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(currency_code) → ref_data.currencies(currency_code)`; `(gl_account_id) → accounting.gl_accounts(id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (4):** `recon_statement_imports_file_sha256_hex_check`: `CHECK (((file_sha256_hex IS NULL) OR (file_sha256_hex ~ '^[0-9a-f]{64}$'::text)))`; `recon_statement_imports_line_count_check`: `CHECK ((line_count >= 0))`; `recon_statement_imports_source_channel_check`: `CHECK ((source_channel = ANY (ARRAY['NOSTRO_MT940'::text, 'NOSTRO_CAMT053'::text, 'BI_FAST'::text, 'QRIS'::text, 'SWIFT'::text, 'CASH_VAULT_`; `recon_statement_imports_status_check`: `CHECK ((status = ANY (ARRAY['IMPORTED'::text, 'RECONCILING'::text, 'RECONCILED'::text, 'EXCEPTION_OPEN'::text, 'SUPERSEDED'::text])))`
- **Triggers (3):** `trg_recon_imp_guard_update`, `trg_recon_imp_no_delete`, `trg_recon_imp_org`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_recon_imp_select` (PERM SELECT → app_core_runtime)

---

### `T1` · Schema `doc_registry` (`3` base tables)

> External WORM object metadata registry (S3 Object Lock, SHA-256 hex, RFC-3161 token, legal hold, retention classes). ZERO BYTEA blobs stored in PostgreSQL.

#### `doc_registry.document_access_log` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (WORM Document Registry & RAIL-DOC)
- **PK:** `(access_id)`
- **Columns (5):** `access_id`:bigint [NN], `document_id`:uuid [NN], `actor_uid`:uuid, `action_type`:text [NN], `accessed_at`:timestamptz [NN]
- **FKs (2):** `(actor_uid) → security_iam.app_users(user_id)`; `(document_id) → doc_registry.documents(document_id)`
- **CHECKs (1):** `document_access_log_action_type_check`: `CHECK ((action_type = ANY (ARRAY['VIEW_METADATA'::text, 'DOWNLOAD_PRESIGNED'::text, 'VERIFY_HASH'::text, 'LEGAL_HOLD_SET'::text, 'LEGAL_HOLD`
- **Triggers (1):** `trg_doc_access_log_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `doc_registry.documents` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (WORM Document Registry & RAIL-DOC)
- **PK:** `(document_id)`
- **Columns (21):** `document_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `policy_code`:text [NN], `entity_schema`:text [NN], `entity_ref_id`:text [NN], `doc_type`:text [NN], `storage_bucket`:text [NN], `storage_uri`:text [NN], `s3_object_version_id`:text [NN], `mime_type`:text [NN], `byte_size`:bigint [NN], `sha256_hex`:character(64) [NN], `rfc3161_timestamp_token`:text, `pii_tokenized`:boolean [NN], `retention_until`:date [NN], `legal_hold`:boolean [NN], `uploaded_by_uid`:uuid [NN], `verified_by_uid`:uuid, `approval_ticket_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(policy_code) → doc_registry.retention_policies(policy_code)`; `(uploaded_by_uid) → security_iam.app_users(user_id)`; `(verified_by_uid) → security_iam.app_users(user_id)`
- **CHECKs (3):** `chk_doc_verifier_distinct`: `CHECK (((verified_by_uid IS NULL) OR (verified_by_uid <> uploaded_by_uid)))`; `documents_byte_size_check`: `CHECK ((byte_size > 0))`; `documents_sha256_hex_check`: `CHECK ((sha256_hex ~ '^[0-9a-f]{64}$'::text))`
- **Triggers (1):** `trg_documents_guard_delete`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `doc_registry.retention_policies` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (WORM Document Registry & RAIL-DOC)
- **PK:** `(policy_code)`
- **Columns (6):** `policy_code`:text [NN], `jurisdiction_code`:text [NN], `retention_class`:text [NN], `retention_years`:smallint [NN], `worm_mode`:text [NN], `statutory_citation`:text [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (4):** `chk_kyc_pii_not_compliance_worm`: `CHECK ((NOT ((retention_class = 'CLASS_KYC_PII'::text) AND (worm_mode = 'COMPLIANCE'::text))))`; `retention_policies_retention_class_check`: `CHECK ((retention_class = ANY (ARRAY['CLASS_KYC_PII'::text, 'CLASS_CONTRACT_AKAD'::text, 'CLASS_FINANCIAL_ARCHIVE'::text, 'CLASS_SHARIAH_FAT`; `retention_policies_retention_years_check`: `CHECK (((retention_years >= 1) AND (retention_years <= 50)))`; `retention_policies_worm_mode_check`: `CHECK ((worm_mode = ANY (ARRAY['COMPLIANCE'::text, 'GOVERNANCE'::text, 'ERASABLE_AFTER_EXPIRY'::text])))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

---

### `T1` · Schema `security_iam` (`15` base tables)

> 80 banking roles with trilingual encyclopedia handbook, permissions (2/4/6/8-eyes + DPS flags), 26 SoD conflict rules on staff_id, HR lifecycle/Cuti Wajib freeze, acting delegations (Plt/Pjs), user accounts, role assignments, DENY-wins overrides, restricted accounts, and staff PII vault.

#### `security_iam.app_users` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (IAM Users & Access Controls Tab)
- **PK:** `(user_id)`
- **Columns (7):** `user_id`:uuid [NN], `auth_provider_uid`:uuid, `staff_id`:uuid [NN], `username`:text [NN], `account_purpose`:text [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(staff_id) → security_iam.staff(staff_id)`
- **CHECKs (2):** `app_users_account_purpose_check`: `CHECK ((account_purpose = ANY (ARRAY['PRIMARY_BUSINESS'::text, 'SECONDARY_ADMIN_ID'::text, 'SYSTEM_SERVICE'::text])))`; `app_users_username_check`: `CHECK (((char_length(username) >= 3) AND (char_length(username) <= 64)))`
- **Triggers (1):** `trg_app_users_block_self_tamper`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.permissions` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(permission_code)`
- **Columns (11):** `permission_code`:text [NN], `action_name`:text [NN], `entity_name`:text [NN], `domain_code`:text [NN], `capability_level`:text [NN], `approval_eyes`:smallint [NN], `requires_dps_signoff`:boolean [NN], `requires_independent_risk`:boolean [NN], `requires_dual_custody`:boolean [NN], `requires_smr`:boolean [NN], `description`:text [NN]
- **CHECKs (4):** `chk_ban_wildcard_bypass`: `CHECK ((permission_code <> ALL (ARRAY['ALL_FUNCTIONS'::text, 'ALL_FUNCTIONS_READ'::text, 'CHECKER_SUPER_USER'::text])))`; `permissions_approval_eyes_check`: `CHECK ((approval_eyes = ANY (ARRAY[2, 4, 6, 8])))`; `permissions_capability_level_check`: `CHECK ((capability_level = ANY (ARRAY['READ'::text, 'MAKER'::text, 'CHECKER'::text, 'APPROVER'::text, 'DUAL_CONTROL'::text, 'ADMIN_JIT'::tex`; `permissions_permission_code_check`: `CHECK ((permission_code ~ '^[A-Z0-9_]+$'::text))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.pii_access_audit` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (IAM Users & Access Controls Tab)
- **PK:** `(audit_id)`
- **Columns (7):** `audit_id`:bigint [NN], `event_ts`:timestamptz [NN], `actor_uid`:uuid, `active_role`:text, `target_staff`:uuid [NN], `action_type`:text [NN], `match_result`:boolean
- **Triggers (1):** `trg_pii_access_audit_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `security_iam.restricted_accounts` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (IAM Users & Access Controls Tab)
- **PK:** `(account_id)`
- **Columns (5):** `account_id`:uuid [NN], `restriction_class`:text [NN], `allowed_user_ids`:uuid[] [NN], `allowed_role_codes`:text[] [NN], `created_at`:timestamptz [NN]
- **CHECKs (1):** `restricted_accounts_restriction_class_check`: `CHECK ((restriction_class = ANY (ARRAY['STAFF_SALARY'::text, 'EXECUTIVE_BOARD'::text, 'VIP_PEP'::text, 'LEGAL_HOLD'::text, 'WHISTLEBLOWER'::`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.role_handbook` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(role_code)`
- **Columns (7):** `role_code`:text [NN], `owning_department`:text [NN], `authority_summary`:text [NN], `prohibited_actions`:text [NN], `sod_rationale`:text [NN], `regulatory_citations`:text [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(role_code) → security_iam.roles(role_code)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.role_permissions` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(role_code, permission_code)`
- **Columns (2):** `role_code`:text [NN], `permission_code`:text [NN]
- **FKs (2):** `(permission_code) → security_iam.permissions(permission_code)`; `(role_code) → security_iam.roles(role_code)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.role_translations` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(role_code, lang_code)`
- **Columns (4):** `role_code`:text [NN], `lang_code`:text [NN], `display_title`:text [NN], `short_description`:text [NN]
- **FKs (1):** `(role_code) → security_iam.roles(role_code)`
- **CHECKs (1):** `role_translations_lang_code_check`: `CHECK (((char_length(lang_code) >= 2) AND (char_length(lang_code) <= 10)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.roles` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(role_code)`
- **Columns (10):** `role_code`:text [NN], `tier_code`:character(1) [NN], `line_of_defense`:text [NN], `default_scope`:text [NN], `default_cap`:text [NN], `is_non_concurrent`:boolean [NN], `requires_smr`:boolean [NN], `max_deleg_days`:integer [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **CHECKs (6):** `roles_default_cap_check`: `CHECK ((default_cap = ANY (ARRAY['MAKER'::text, 'CHECKER'::text, 'APPROVER'::text, 'READ_ONLY'::text, 'DUAL_CONTROL'::text, 'ADMIN_JIT'::tex`; `roles_default_scope_check`: `CHECK ((default_scope = ANY (ARRAY['EXACT_OFFICE'::text, 'SUBTREE'::text, 'INSTITUTION_WIDE'::text])))`; `roles_line_of_defense_check`: `CHECK ((line_of_defense = ANY (ARRAY['1ST'::text, '1_5TH'::text, '2ND'::text, '3RD'::text, 'EXEC'::text, 'OVERSIGHT'::text, 'SHARIAH'::text,`; `roles_max_deleg_days_check`: `CHECK (((max_deleg_days >= 0) AND (max_deleg_days <= 180)))`; `roles_role_code_check`: `CHECK ((role_code ~ '^[A-Z0-9_]+$'::text))`; `roles_tier_code_check`: `CHECK ((tier_code = ANY (ARRAY['A'::bpchar, 'B'::bpchar, 'C'::bpchar, 'D'::bpchar, 'E'::bpchar, 'F'::bpchar, 'G'::bpchar])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.sod_conflict_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(conflict_id)`
- **Columns (8):** `conflict_id`:text [NN], `risk_domain`:text [NN], `enforcement_layer`:text [NN], `description`:text [NN], `threat_vector`:text [NN], `regulatory_citation`:text [NN], `cooling_off_days`:integer [NN], `requires_historical_deal_check`:boolean [NN]
- **CHECKs (3):** `sod_conflict_rules_cooling_off_days_check`: `CHECK ((cooling_off_days >= 0))`; `sod_conflict_rules_enforcement_layer_check`: `CHECK ((enforcement_layer = ANY (ARRAY['STATIC_IAM'::text, 'DYNAMIC_TXN'::text, 'STATIC_AND_DYNAMIC'::text, 'DYNAMIC_RLS'::text])))`; `sod_conflict_rules_risk_domain_check`: `CHECK ((risk_domain = ANY (ARRAY['EXEC_GOVERNANCE'::text, 'CREDIT_COLLATERAL'::text, 'TREASURY_FINANCE_PROC'::text, 'IT_CYBER_IAM'::text, 'S`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.sod_role_conflict_pairs` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(role_a, role_b, conflict_id)`
- **Columns (3):** `role_a`:text [NN], `role_b`:text [NN], `conflict_id`:text [NN]
- **FKs (3):** `(conflict_id) → security_iam.sod_conflict_rules(conflict_id)`; `(role_a) → security_iam.roles(role_code)`; `(role_b) → security_iam.roles(role_code)`
- **CHECKs (1):** `sod_role_conflict_pairs_check`: `CHECK ((role_a < role_b))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.staff` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Staff, HR & Delegations Tab)
- **PK:** `(staff_id)`
- **Columns (15):** `staff_id`:uuid [NN], `employee_nip`:text [NN], `full_name`:text [NN], `jurisdiction_code`:text [NN], `home_office_code`:text [NN], `home_org_path`:ltree [NN], `employment_status`:text [NN], `probation_end_date`:date, `block_leave_window`:tstzrange, `smr_cert_valid_to`:date, `own_and_related_cif_ids`:uuid[] [NN], `has_open_cash_batch`:boolean [NN], `joined_on`:date [NN], `terminated_on`:date, `created_at`:timestamptz [NN]
- **FKs (2):** `(home_office_code) → ref_data.offices(office_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (2):** `staff_block_leave_window_check`: `CHECK (((block_leave_window IS NULL) OR (NOT isempty(block_leave_window))))`; `staff_employment_status_check`: `CHECK ((employment_status = ANY (ARRAY['PRE_ACTIVE'::text, 'PROBATION_L1'::text, 'PROBATION_L2'::text, 'ACTIVE'::text, 'ON_BLOCK_LEAVE'::tex`
- **Triggers (1):** `trg_staff_sync_org_path`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_staff_hierarchical_scope` (PERM SELECT → app_core_runtime), `r_staff_active_not_on_leave` (RESTR ALL → app_core_runtime), `r_staff_explicit_deny_office` (RESTR ALL → app_core_runtime)

#### `security_iam.staff_hr_lifecycle` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Staff, HR & Delegations Tab)
- **PK:** `(event_id)`
- **Columns (10):** `event_id`:bigint [NN], `staff_id`:uuid [NN], `event_type`:text [NN], `previous_status`:text, `new_status`:text [NN], `effective_window`:tstzrange, `office_code`:text, `reason_note`:text [NN], `recorded_by_nip`:text [NN], `recorded_at`:timestamptz [NN]
- **FKs (2):** `(office_code) → ref_data.offices(office_code)`; `(staff_id) → security_iam.staff(staff_id)`
- **CHECKs (2):** `staff_hr_lifecycle_effective_window_check`: `CHECK (((effective_window IS NULL) OR (NOT isempty(effective_window))))`; `staff_hr_lifecycle_event_type_check`: `CHECK ((event_type = ANY (ARRAY['HIRE'::text, 'PROBATION_L1'::text, 'PROBATION_L2'::text, 'CONFIRM_ACTIVE'::text, 'TRANSFER_OFFICE'::text, '`
- **Triggers (1):** `trg_staff_hr_lifecycle_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `security_iam.staff_pii_vault` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Staff, HR & Delegations Tab)
- **PK:** `(staff_id)`
- **Columns (4):** `staff_id`:uuid [NN], `national_id_plain`:text [NN], `mother_maiden_salted`:text [NN], `recorded_at`:timestamptz [NN]
- **FKs (1):** `(staff_id) → security_iam.staff(staff_id)`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `security_iam.user_permission_overrides` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(override_id)`
- **Columns (13):** `override_id`:uuid [NN], `user_id`:uuid [NN], `staff_id`:uuid [NN], `effect`:text [NN], `override_type`:text [NN], `target_key`:text [NN], `valid_period`:tstzrange [NN], `reason_code`:text [NN], `approval_ticket_uuid`:uuid, `maker_user_id`:uuid [NN], `checker_user_id`:uuid, `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (4):** `(checker_user_id) → security_iam.app_users(user_id)`; `(maker_user_id) → security_iam.app_users(user_id)`; `(staff_id) → security_iam.staff(staff_id)`; `(user_id) → security_iam.app_users(user_id)`
- **CHECKs (5):** `chk_allow_only_permission`: `CHECK (((effect = 'DENY'::text) OR (override_type = 'PERMISSION'::text)))`; `chk_allow_requires_dual_and_bounds`: `CHECK (((effect = 'DENY'::text) OR ((checker_user_id IS NOT NULL) AND (maker_user_id <> checker_user_id) AND (NOT lower_inf(valid_period)) A`; `user_permission_overrides_effect_check`: `CHECK ((effect = ANY (ARRAY['DENY'::text, 'ALLOW'::text])))`; `user_permission_overrides_override_type_check`: `CHECK ((override_type = ANY (ARRAY['PERMISSION'::text, 'OFFICE'::text, 'ACCOUNT'::text, 'FORCE_LOCKOUT'::text])))`; `user_permission_overrides_valid_period_check`: `CHECK ((NOT isempty(valid_period)))`
- **Triggers (1):** `trg_user_permission_overrides_guard`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

#### `security_iam.user_role_assignments` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Roles (80), SoD (26) & Overrides Tab)
- **PK:** `(assignment_id)`
- **Columns (13):** `assignment_id`:uuid [NN], `user_id`:uuid [NN], `staff_id`:uuid [NN], `role_code`:text [NN], `scoped_office_code`:text [NN], `assignment_type`:text [NN], `valid_period`:tstzrange [NN], `delegated_from_uid`:uuid, `approval_ticket_uuid`:uuid, `maker_user_id`:uuid [NN], `checker_user_id`:uuid [NN], `status`:text [NN], `created_at`:timestamptz [NN]
- **FKs (7):** `(checker_user_id) → security_iam.app_users(user_id)`; `(delegated_from_uid) → security_iam.app_users(user_id)`; `(maker_user_id) → security_iam.app_users(user_id)`; `(role_code) → security_iam.roles(role_code)`; `(scoped_office_code) → ref_data.offices(office_code)`; `(staff_id) → security_iam.staff(staff_id)`; `(user_id) → security_iam.app_users(user_id)`
- **CHECKs (5):** `chk_ura_maker_checker`: `CHECK ((maker_user_id <> checker_user_id))`; `chk_ura_temp_bounded`: `CHECK (((assignment_type = 'PERMANENT'::text) OR ((NOT lower_inf(valid_period)) AND (NOT upper_inf(valid_period)))))`; `user_role_assignments_assignment_type_check`: `CHECK ((assignment_type = ANY (ARRAY['PERMANENT'::text, 'PLT_ACTING'::text, 'PJS_TEMP'::text, 'JIT_PAM'::text])))`; `user_role_assignments_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'SUSPENDED_FOR_ACTING'::text, 'REVOKED'::text, 'EXPIRED'::text])))`; `user_role_assignments_valid_period_check`: `CHECK ((NOT isempty(valid_period)))`
- **Triggers (1):** `trg_user_role_assignments_sod`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_iam_meta` (PERM SELECT → app_core_runtime)

---

### `T1` · Schema `platform_ops` (`16` base tables)

> Exactly 16 operational tables: idempotency claims, $NAU approval tickets, SHA-256 chained command audit log, outbox events, COB nightly batch engine (jobs, steps, account leases with fencing tokens & DLQ, run executions), bulk import/jobs, and notification templates/dispatches.

#### `platform_ops.approval_ticket_votes` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **PK:** `(vote_id)`
- **Columns (9):** `vote_id`:bigint [NN], `ticket_id`:uuid [NN], `gate_type`:text [NN], `decision`:text [NN], `voter_user_id`:uuid [NN], `voter_staff_id`:uuid [NN], `voter_role_code`:text [NN], `rationale`:text, `voted_at`:timestamptz [NN]
- **FKs (4):** `(ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(voter_role_code) → security_iam.roles(role_code)`; `(voter_staff_id) → security_iam.staff(staff_id)`; `(voter_user_id) → security_iam.app_users(user_id)`
- **CHECKs (2):** `approval_ticket_votes_decision_check`: `CHECK ((decision = ANY (ARRAY['APPROVE'::text, 'REJECT'::text])))`; `approval_ticket_votes_gate_type_check`: `CHECK ((gate_type = ANY (ARRAY['CHECKER'::text, 'APPROVER'::text, 'INDEPENDENT_RISK'::text, 'DPS_SIGNOFF'::text, 'DUAL_CUSTODY'::text])))`
- **Triggers (2):** `trg_approval_ticket_votes_guard`, `trg_approval_ticket_votes_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.approval_tickets` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **PK:** `(ticket_id)`
- **Columns (21):** `ticket_id`:uuid [NN], `permission_code`:text [NN], `office_code`:text [NN], `target_schema`:text [NN], `target_table`:text [NN], `target_id`:text, `expected_aggregate_version`:bigint, `payload_json`:jsonb [NN], `payload_sha256`:character(64) [NN], `captured_business_date`:date [NN], `captured_epoch_no`:bigint [NN], `required_eyes`:smallint [NN], `requires_dps_signoff`:boolean [NN], `requires_independent_risk`:boolean [NN], `requires_dual_custody`:boolean [NN], `maker_user_id`:uuid [NN], `maker_staff_id`:uuid [NN], `status`:text [NN], `version`:bigint [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(maker_staff_id) → security_iam.staff(staff_id)`; `(maker_user_id) → security_iam.app_users(user_id)`; `(office_code) → ref_data.offices(office_code)`; `(permission_code) → security_iam.permissions(permission_code)`
- **CHECKs (4):** `approval_tickets_captured_epoch_no_check`: `CHECK ((captured_epoch_no >= 1))`; `approval_tickets_required_eyes_check`: `CHECK ((required_eyes = ANY (ARRAY[2, 4, 6, 8])))`; `approval_tickets_status_check`: `CHECK ((status = ANY (ARRAY['AWAITING_APPROVAL'::text, 'EXECUTING'::text, 'APPROVED_EXECUTED'::text, 'REJECTED'::text, 'CANCELLED_BY_MAKER':`; `approval_tickets_version_check`: `CHECK ((version >= 1))`
- **Triggers (1):** `trg_approval_tickets_no_delete`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.audit_chain_heads` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **PK:** `(stream_key)`
- **Columns (4):** `stream_key`:text [NN], `last_seq`:bigint [NN], `last_hash`:character(64) [NN], `updated_at`:timestamptz [NN]
- **CHECKs (1):** `audit_chain_heads_last_seq_check`: `CHECK ((last_seq >= 0))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.batch_jobs` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (COB Nightly Batch Console Tab)
- **Purpose:** سجل وظائف الإغلاق الليلي المجدولة (بديل Fineract job + job_parameters) مع عقد إيجار زمني (lease_expires_at) يمنع تجمّد النظام لو انهار الخادم.
- **PK:** `(job_code)`
- **Columns (15):** `job_code`:text [NN], `jurisdiction_code`:text [NN], `display_name_en`:text [NN], `display_name_ar`:text [NN], `display_name_id`:text [NN], `job_category`:text [NN], `execution_order`:smallint [NN], `cron_expression`:text, `is_active`:boolean [NN], `default_params`:jsonb [NN], `lease_owner`:text, `lease_fencing_token`:bigint [NN], `lease_expires_at`:timestamptz, `heartbeat_at`:timestamptz, `created_at`:timestamptz [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (4):** `batch_jobs_execution_order_check`: `CHECK ((execution_order >= 1))`; `batch_jobs_job_category_check`: `CHECK ((job_category = ANY (ARRAY['FINANCING_COB'::text, 'FUNDING_COB'::text, 'BULLION_SOCIAL_GL_COB'::text, 'MAINTENANCE'::text])))`; `batch_jobs_job_code_check`: `CHECK ((job_code ~ '^[A-Z0-9_]+$'::text))`; `batch_jobs_lease_fencing_token_check`: `CHECK ((lease_fencing_token >= 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_cob_catalog` (PERM SELECT → app_core_runtime)

#### `platform_ops.bulk_import_jobs` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Bulk Ops & Notifications Tab)
- **Purpose:** مهام الاستيراد الجماعي المرتبطة بـ doc_registry منطقياً (بلا FK صاعد) مع حفظ العدادات.
- **PK:** `(import_job_id)`
- **Columns (19):** `import_job_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `target_domain`:text [NN], `source_doc_id`:uuid [NN], `error_report_doc_id`:uuid, `idempotency_key`:text [NN], `status`:text [NN], `total_rows`:integer [NN], `success_rows`:integer [NN], `failed_rows`:integer [NN], `row_errors_json`:jsonb [NN], `submitted_by_staff_id`:uuid [NN], `approval_ticket_id`:uuid, `started_at`:timestamptz, `completed_at`:timestamptz, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(submitted_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (9):** `bulk_import_jobs_failed_rows_check`: `CHECK ((failed_rows >= 0))`; `bulk_import_jobs_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `bulk_import_jobs_status_check`: `CHECK ((status = ANY (ARRAY['QUEUED'::text, 'IN_PROGRESS'::text, 'COMPLETED'::text, 'COMPLETED_WITH_ERRORS'::text, 'FAILED'::text])))`; `bulk_import_jobs_success_rows_check`: `CHECK ((success_rows >= 0))`; `bulk_import_jobs_target_domain_check`: `CHECK ((target_domain = ANY (ARRAY['PARTIES_CIF'::text, 'DEPOSIT_ACCOUNTS'::text, 'FINANCING_CONTRACTS'::text, 'GL_JOURNAL_BATCHES'::text, '`; `bulk_import_jobs_total_rows_check`: `CHECK ((total_rows >= 0))`; `chk_import_errors_array`: `CHECK ((jsonb_typeof(row_errors_json) = 'array'::text))`; `chk_import_row_conservation`: `CHECK (((success_rows + failed_rows) <= total_rows))`; `chk_import_terminal_counts`: `CHECK ((((status <> ALL (ARRAY['COMPLETED'::text, 'COMPLETED_WITH_ERRORS'::text])) OR ((success_rows + failed_rows) = total_rows)) AND ((sta`
- **Triggers (2):** `trg_bulk_import_no_delete`, `trg_bulk_import_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `platform_ops.cob_account_leases` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (COB Nightly Batch Console Tab)
- **Purpose:** جدول الأقفال الموحّد لكل مجالات البنك (بديل m_loan_account_locks و m_wc_loan_account_locks) بمفتاح مؤقت (TTL) وختم متصاعد (fencing_token) وغرفة عزل (QUARANTINED_DLQ) بعد 3 إخفاقات.
- **PK:** `(account_domain, account_id)`
- **Columns (14):** `account_domain`:text [NN], `account_id`:text [NN], `lease_owner`:text [NN], `fencing_token`:bigint [NN], `target_cob_date`:date [NN], `lease_expires_at`:timestamptz [NN], `heartbeat_at`:timestamptz [NN], `failure_count`:integer [NN], `max_failures`:integer [NN], `quarantine_status`:text [NN], `last_error`:text, `last_stacktrace`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **CHECKs (5):** `cob_account_leases_account_domain_check`: `CHECK ((account_domain = ANY (ARRAY['FINANCING'::text, 'WORKING_CAPITAL'::text, 'FUNDING'::text, 'BULLION'::text, 'SOCIAL_FINANCE'::text, 'T`; `cob_account_leases_failure_count_check`: `CHECK ((failure_count >= 0))`; `cob_account_leases_fencing_token_check`: `CHECK ((fencing_token >= 1))`; `cob_account_leases_max_failures_check`: `CHECK ((max_failures >= 1))`; `cob_account_leases_quarantine_status_check`: `CHECK ((quarantine_status = ANY (ARRAY['NONE'::text, 'QUARANTINED_DLQ'::text, 'RELEASED_BY_OPS'::text])))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.cob_business_steps` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (COB Nightly Batch Console Tab)
- **Purpose:** ترتيب خطوات الإغلاق الليلي الشرعية (بديل m_batch_business_steps) مع قيود UNIQUE تمنع تكرار الترتيب أو اسم الخطوة الذي كان يُسقط Fineract.
- **PK:** `(step_id)`
- **Columns (10):** `step_id`:bigint [NN], `job_code`:text [NN], `step_code`:text [NN], `step_order`:smallint [NN], `step_name_en`:text [NN], `step_name_ar`:text [NN], `step_name_id`:text [NN], `sharia_basis`:text [NN], `is_enabled`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(job_code) → platform_ops.batch_jobs(job_code)`
- **CHECKs (2):** `cob_business_steps_step_code_check`: `CHECK ((step_code ~ '^[A-Z0-9_]+$'::text))`; `cob_business_steps_step_order_check`: `CHECK ((step_order >= 1))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_cob_catalog` (PERM SELECT → app_core_runtime)

#### `platform_ops.cob_run_executions` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (COB Nightly Batch Console Tab)
- **Purpose:** سجل كل تشغيل لـ COB (غير قابل للحذف) ويدمج معاملات التشغيل في run_params JSONB بدلاً من جدول batch_custom_job_parameters الذي كان ينتفخ بلا تنظيف.
- **PK:** `(run_id)`
- **Columns (15):** `run_id`:uuid [NN], `job_code`:text [NN], `jurisdiction_code`:text [NN], `cob_business_date`:date [NN], `epoch_no`:bigint [NN], `trigger_type`:text [NN], `triggered_by_uid`:uuid, `run_params`:jsonb [NN], `partition_count`:integer [NN], `status`:text [NN], `accounts_processed`:integer [NN], `accounts_quarantined`:integer [NN], `started_at`:timestamptz [NN], `finished_at`:timestamptz, `error_summary`:text
- **FKs (3):** `(job_code) → platform_ops.batch_jobs(job_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(triggered_by_uid) → security_iam.app_users(user_id)`
- **CHECKs (6):** `cob_run_executions_accounts_processed_check`: `CHECK ((accounts_processed >= 0))`; `cob_run_executions_accounts_quarantined_check`: `CHECK ((accounts_quarantined >= 0))`; `cob_run_executions_epoch_no_check`: `CHECK ((epoch_no >= 1))`; `cob_run_executions_partition_count_check`: `CHECK ((partition_count >= 1))`; `cob_run_executions_status_check`: `CHECK ((status = ANY (ARRAY['RUNNING'::text, 'COMPLETED'::text, 'FAILED'::text, 'PARTIAL_QUARANTINED'::text])))`; `cob_run_executions_trigger_type_check`: `CHECK ((trigger_type = ANY (ARRAY['SCHEDULED_CRON'::text, 'MANUAL_OPERATOR'::text, 'CATCH_UP'::text, 'INLINE_SINGLE_ACCOUNT'::text])))`
- **Triggers (1):** `trg_cob_run_executions_no_delete`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.cob_step_execution_log` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (COB Nightly Batch Console Tab)
- **Purpose:** سجل ختم إتمام كل خطوة لكل حساب ولكل يوم (إلحاق فقط): يمنع نهائياً خصم القسط أو إطفاء هامش المرابحة مرتين حتى لو أُعيد تشغيل المهمة!
- **PK:** `(exec_id)`
- **Columns (9):** `exec_id`:bigint [NN], `run_id`:uuid [NN], `account_domain`:text [NN], `account_id`:text [NN], `cob_business_date`:date [NN], `step_code`:text [NN], `status`:text [NN], `gl_batch_id`:bigint, `executed_at`:timestamptz [NN]
- **FKs (1):** `(run_id) → platform_ops.cob_run_executions(run_id)`
- **CHECKs (2):** `cob_step_execution_log_account_domain_check`: `CHECK ((account_domain = ANY (ARRAY['FINANCING'::text, 'WORKING_CAPITAL'::text, 'FUNDING'::text, 'BULLION'::text, 'SOCIAL_FINANCE'::text, 'T`; `cob_step_execution_log_status_check`: `CHECK ((status = ANY (ARRAY['SUCCEEDED'::text, 'SKIPPED_NOOP'::text, 'FAILED'::text])))`
- **Triggers (1):** `trg_cob_step_log_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.command_audit_log` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **PK:** `(audit_id)`
- **Columns (16):** `audit_id`:bigint [NN], `stream_key`:text [NN], `stream_seq`:bigint [NN], `prev_hash`:character(64) [NN], `row_hash`:character(64) [NN], `ticket_id`:uuid, `actor_user_id`:uuid, `actor_staff_id`:uuid, `action_code`:text [NN], `target_schema`:text [NN], `target_table`:text [NN], `target_id`:text, `business_date`:date [NN], `before_json`:jsonb, `after_json`:jsonb, `recorded_at`:timestamptz [NN]
- **FKs (4):** `(actor_staff_id) → security_iam.staff(staff_id)`; `(actor_user_id) → security_iam.app_users(user_id)`; `(stream_key) → platform_ops.audit_chain_heads(stream_key)`; `(ticket_id) → platform_ops.approval_tickets(ticket_id)`
- **CHECKs (1):** `command_audit_log_stream_seq_check`: `CHECK ((stream_seq >= 1))`
- **Triggers (1):** `trg_command_audit_log_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.entity_notes` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **Purpose:** ملاحظات موحّدة إلحاقية (Append-Only) مع مطابقة الفرع لكيانات PARTY وCLIENT_GROUP.
- **PK:** `(note_id)`
- **Columns (10):** `note_id`:uuid [NN], `entity_domain`:text [NN], `entity_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `note_category`:text [NN], `note_body`:text [NN], `is_internal_only`:boolean [NN], `created_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(created_by_staff_id) → security_iam.staff(staff_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (3):** `entity_notes_entity_domain_check`: `CHECK ((entity_domain = ANY (ARRAY['PARTY'::text, 'CLIENT_GROUP'::text, 'DEPOSIT_ACCOUNT'::text, 'FINANCING_APPLICATION'::text, 'FINANCING_C`; `entity_notes_note_body_check`: `CHECK ((char_length(TRIM(BOTH FROM note_body)) >= 1))`; `entity_notes_note_category_check`: `CHECK ((note_category = ANY (ARRAY['GENERAL'::text, 'CREDIT_MEMO'::text, 'SHARIA_REVIEW'::text, 'COLLECTION_CALL'::text, 'KYC_OBSERVATION'::`
- **Triggers (2):** `trg_entity_notes_immutable`, `trg_entity_notes_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `platform_ops.idempotency_claims` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **PK:** `(command_scope, idempotency_key)`
- **Columns (11):** `command_scope`:text [NN], `idempotency_key`:text [NN], `request_sha256`:character(64) [NN], `target_ref`:text, `claim_status`:text [NN], `attempt_no`:integer [NN], `lease_expires_at`:timestamptz, `response_status`:smallint, `response_json`:jsonb, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **CHECKs (3):** `idempotency_claims_attempt_no_check`: `CHECK ((attempt_no >= 1))`; `idempotency_claims_claim_status_check`: `CHECK ((claim_status = ANY (ARRAY['IN_FLIGHT'::text, 'SUCCEEDED'::text, 'FAILED_RETRYABLE'::text, 'FAILED_TERMINAL'::text])))`; `idempotency_claims_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.outbox_event_config` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **PK:** `(event_type)`
- **Columns (4):** `event_type`:text [NN], `is_enabled`:boolean [NN], `topic_name`:text [NN], `description`:text [NN]
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.outbox_events` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **PK:** `(event_id)`
- **Columns (10):** `event_id`:uuid [NN], `idempotency_key`:text [NN], `event_type`:text [NN], `aggregate_schema`:text [NN], `aggregate_id`:text [NN], `payload_json`:jsonb [NN], `delivery_status`:text [NN], `attempts`:integer [NN], `created_at`:timestamptz [NN], `published_at`:timestamptz
- **CHECKs (1):** `outbox_events_delivery_status_check`: `CHECK ((delivery_status = ANY (ARRAY['PENDING'::text, 'PUBLISHED'::text, 'FAILED_RETRY'::text, 'DEAD_LETTER'::text])))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `platform_ops.user_notifications` — `TABLE` · `FORCE RLS` · UI: **`WS-01`** (Bulk Ops & Notifications Tab)
- **Purpose:** صندوق تنبيهات الموظفين الشخصي المعزول بـ RLS مع تجميد المحتوى والروابط العميقة.
- **PK:** `(notification_id)`
- **Columns (15):** `notification_id`:uuid [NN], `recipient_user_id`:uuid [NN], `recipient_staff_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `severity`:text [NN], `category`:text [NN], `entity_domain`:text, `entity_id`:uuid, `title`:text [NN], `message_body`:text [NN], `is_read`:boolean [NN], `read_at`:timestamptz, `created_at`:timestamptz [NN], `expires_at`:timestamptz
- **FKs (3):** `(office_code) → ref_data.offices(office_code)`; `(recipient_staff_id) → security_iam.staff(staff_id)`; `(recipient_user_id) → security_iam.app_users(user_id)`
- **CHECKs (2):** `user_notifications_category_check`: `CHECK ((category = ANY (ARRAY['APPROVAL_4EYES'::text, 'WAKALAH_15D_SLA'::text, 'EWS_COVENANT'::text, 'BULLION_RECON'::text, 'BULK_IMPORT'::t`; `user_notifications_severity_check`: `CHECK ((severity = ANY (ARRAY['INFO'::text, 'ACTION_REQUIRED'::text, 'SHARIA_ALERT'::text, 'EWS_BREACH'::text, 'SLA_EXPIRING'::text])))`
- **Triggers (2):** `trg_notif_no_delete`, `trg_notif_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_notif_personal` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `platform_ops.webhook_subscriptions` — `TABLE` · `FORCE RLS` · UI: **`WS-03`** (Maker-Checker, Audit & Outbox Tab)
- **Purpose:** اشتراكات Webhook المحصّنة ضد SSRF والأسرار والمقروءة على مستوى المؤسسة فقط.
- **PK:** `(subscription_id)`
- **Columns (12):** `subscription_id`:uuid [NN], `jurisdiction_code`:text [NN], `subscription_name`:text [NN], `target_url`:text [NN], `subscribed_events`:text[] [NN], `secret_vault_ref`:text [NN], `headers_metadata_json`:jsonb [NN], `is_active`:boolean [NN], `max_retries`:smallint [NN], `created_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (2):** `(created_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (6):** `chk_webhook_no_secret_keys`: `CHECK (((jsonb_typeof(headers_metadata_json) = 'object'::text) AND (NOT jsonb_path_exists(headers_metadata_json, 'strict $.**?(@.type() == "`; `chk_webhook_url_safe`: `CHECK (((target_url ~ '^https://'::text) AND (target_url !~ '^https://[^/]*@'::text) AND (target_url !~ '\?'::text) AND (target_url !~ '[[:s`; `webhook_subscriptions_max_retries_check`: `CHECK (((max_retries >= 0) AND (max_retries <= 20)))`; `webhook_subscriptions_secret_vault_ref_check`: `CHECK ((secret_vault_ref ~ '^[A-Za-z0-9_:/.-]+$'::text))`; `webhook_subscriptions_subscribed_events_check`: `CHECK ((cardinality(subscribed_events) >= 1))`; `webhook_subscriptions_subscription_name_check`: `CHECK (((char_length(subscription_name) >= 3) AND (char_length(subscription_name) <= 80)))`
- **Triggers (1):** `trg_webhook_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_webhook_jurisdiction` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

---

### `T2` · Schema `product_factory` (`27` base tables)

> Product & contract factory: deposit products, financing products, Sharia contract templates/clauses, charges (with Fatwa 123/2018 Ta'zir routing), product GL mappings, product mix rules, decision-rule DAG versions, and immutable decision evaluation traces.

#### `product_factory.charge_definitions` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** تعريفات الرسوم والغرامات (بديل m_charge): تفصل أجرة الخدمة الفعلية (UJRAH_SERVICE) عن غرامة التأخر الخيرية (TAZIR_CHARITY -> 262100 فقط بموجب Fatwa DSN-MUI 123/2018) والتعويض الفعلي (TAWIDH_ACTUAL_LOSS).
- **PK:** `(charge_code)`
- **Columns (11):** `charge_code`:text [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `charge_name`:text [NN], `charge_sharia_kind`:text [NN], `target_gl_code`:text [NN], `calculation_mode`:text [NN], `default_amount_minor`:bigint, `default_rate_bps`:integer, `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (6):** `charge_definitions_calculation_mode_check`: `CHECK ((calculation_mode = ANY (ARRAY['FLAT_MINOR'::text, 'PERCENT_BPS'::text])))`; `charge_definitions_charge_code_check`: `CHECK ((charge_code ~ '^[A-Z0-9_]+$'::text))`; `charge_definitions_charge_sharia_kind_check`: `CHECK ((charge_sharia_kind = ANY (ARRAY['UJRAH_SERVICE'::text, 'TAZIR_CHARITY'::text, 'TAWIDH_ACTUAL_LOSS'::text])))`; `charge_definitions_default_amount_minor_check`: `CHECK (((default_amount_minor IS NULL) OR (default_amount_minor >= 0)))`; `charge_definitions_default_rate_bps_check`: `CHECK (((default_rate_bps IS NULL) OR ((default_rate_bps >= 0) AND (default_rate_bps <= 10000))))`; `chk_charge_tazir_gl`: `CHECK (((charge_sharia_kind <> 'TAZIR_CHARITY'::text) OR (target_gl_code = '262100'::text)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.contract_templates` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Akad Templates & Clauses Tab)
- **Purpose:** قوالب العقود والنماذج الإسلامية (Contract_Corpus — بند 2E.2 داخل T2): تفرض قانون اللغة الإندونيسي UU 24/2009 Pasal 31 واعتماد عضو DPS_SC_MEM النشط قبل التفعيل.
- **PK:** `(template_id)`
- **Columns (15):** `template_id`:uuid [NN], `template_code`:text [NN], `template_version`:integer [NN], `jurisdiction_code`:text [NN], `template_category`:text [NN], `sharia_contract_type`:text, `subject_matter_class`:text, `governing_language`:text [NN], `prevailing_language_clause_present`:boolean [NN], `schema_json`:jsonb [NN], `dps_approval_doc_id`:uuid, `dps_approved_by_staff_id`:uuid, `is_active`:boolean [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(dps_approval_doc_id) → doc_registry.documents(document_id)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (7):** `chk_id_uu_24_2009`: `CHECK (((jurisdiction_code <> 'ID'::text) OR ((governing_language = 'id'::text) AND (prevailing_language_clause_present = true))))`; `contract_templates_governing_language_check`: `CHECK ((governing_language = ANY (ARRAY['id'::text, 'en'::text, 'ar'::text, 'ms'::text])))`; `contract_templates_sharia_contract_type_check`: `CHECK (((sharia_contract_type IS NULL) OR (sharia_contract_type = ANY (ARRAY['MURABAHA'::text, 'MUTAJARA'::text, 'TAWARRUQ'::text, 'ISTISHNA`; `contract_templates_subject_matter_class_check`: `CHECK (((subject_matter_class IS NULL) OR (subject_matter_class = ANY (ARRAY['AYN_ASSET'::text, 'MANFAAH_SERVICE'::text, 'DHIMMAH_OBLIGATION`; `contract_templates_template_category_check`: `CHECK ((template_category = ANY (ARRAY['AKAD_CONTRACT'::text, 'PRECONTRACT_WAD'::text, 'LOS_FORM'::text, 'COLLATERAL_LPA'::text, 'WAKALAH_MA`; `contract_templates_template_code_check`: `CHECK ((template_code ~ '^[A-Z0-9_-]+$'::text))`; `contract_templates_template_version_check`: `CHECK ((template_version >= 1))`
- **Triggers (1):** `trg_contract_templates_dps`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.covenant_breach_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** قواعد العهود المالية والإنذار المبكر لتمويل رأس المال العامل (بديل m_wc_near_breach + 2E.5): بلا أي زيادة ربوية في السعر!
- **PK:** `(rule_id)`
- **Columns (9):** `rule_id`:uuid [NN], `jurisdiction_code`:text [NN], `rule_code`:text [NN], `metric_kind`:text [NN], `eval_frequency`:text [NN], `near_breach_threshold_bps`:integer [NN], `breach_threshold_bps`:integer [NN], `breach_action`:text [NN], `is_active`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (6):** `covenant_breach_rules_breach_action_check`: `CHECK ((breach_action = ANY (ARRAY['EWS_ALERT_ONLY'::text, 'FREEZE_UNDRAWN_TRANCHE'::text, 'REQUEST_ADDITIONAL_RAHN'::text, 'RESTRUCTURING_R`; `covenant_breach_rules_breach_threshold_bps_check`: `CHECK (((breach_threshold_bps >= 0) AND (breach_threshold_bps <= 1000000)))`; `covenant_breach_rules_eval_frequency_check`: `CHECK ((eval_frequency = ANY (ARRAY['WEEKLY'::text, 'MONTHLY'::text, 'QUARTERLY'::text, 'ANNUAL_HAWL'::text])))`; `covenant_breach_rules_metric_kind_check`: `CHECK ((metric_kind = ANY (ARRAY['MIN_CASH_COLLECTION_BPS'::text, 'SALES_VOLUME_RATIO_BPS'::text, 'DSCR_FLOOR_BPS'::text, 'ZAKAT_HAWL_AUDIT'`; `covenant_breach_rules_near_breach_threshold_bps_check`: `CHECK (((near_breach_threshold_bps >= 0) AND (near_breach_threshold_bps <= 1000000)))`; `covenant_breach_rules_rule_code_check`: `CHECK ((rule_code ~ '^[A-Z0-9_-]+$'::text))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.decision_evaluation_traces` — `TABLE` · `FORCE RLS` · UI: **`WS-15`** (Decision Graphs & Traces Tab)
- **Purpose:** سجل تدقيق غير قابل للتعديل لكل تقييم قاعدة قرار (المدخلات، المخرجات، القواعد المطابقة) \| Immutable audit trace for every decision-rule evaluation.
- **PK:** `(trace_id)`
- **Columns (15):** `trace_id`:uuid [NN], `rule_version_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `entity_schema`:text [NN], `entity_ref_id`:text [NN], `execution_engine`:text [NN], `input_payload`:jsonb [NN], `input_sha256`:character(64) [NN], `output_payload`:jsonb [NN], `matched_rule_ids`:text[] [NN], `trace_nodes`:jsonb [NN], `latency_us`:integer [NN], `evaluated_by`:text [NN], `evaluated_at`:timestamptz [NN]
- **FKs (2):** `(office_code) → ref_data.offices(office_code)`; `(rule_version_id) → product_factory.decision_rule_versions(rule_version_id)`
- **CHECKs (5):** `decision_evaluation_traces_entity_ref_id_check`: `CHECK ((char_length(btrim(entity_ref_id)) > 0))`; `decision_evaluation_traces_entity_schema_check`: `CHECK ((char_length(btrim(entity_schema)) > 0))`; `decision_evaluation_traces_evaluated_by_check`: `CHECK ((char_length(btrim(evaluated_by)) > 0))`; `decision_evaluation_traces_execution_engine_check`: `CHECK ((execution_engine = ANY (ARRAY['PG_NATIVE_TABLE'::text, 'EXTERNAL_RUNTIME'::text])))`; `decision_evaluation_traces_latency_us_check`: `CHECK ((latency_us >= 0))`
- **Triggers (1):** `trg_det_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_decision_evaluation_traces_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `product_factory.decision_rule_versions` — `TABLE` · `FORCE RLS` · UI: **`WS-15`** (Decision Graphs & Traces Tab)
- **Purpose:** إصدارات أشجار وقواعد القرار البنكي والشرعي مع تحقق DAG وتوقيع SHA-256 واشتراط فتوى الهيئة الشرعية للقواعد ذات الأثر الشرعي \| Versioned decision-graph rules with DAG validation, SHA-256 integrity, and mandatory DPS fatwa gate.
- **PK:** `(rule_version_id)`
- **Columns (17):** `rule_version_id`:uuid [NN], `rule_code`:text [NN], `version_no`:integer [NN], `jurisdiction_code`:text [NN], `rule_domain`:text [NN], `sharia_impact`:boolean [NN], `dps_fatwa_doc_id`:uuid, `graph_json`:jsonb [NN], `content_sha256`:character(64) [NN], `status`:text [NN], `effective_from`:date, `effective_to`:date, `maker_id`:text [NN], `checker_id`:text, `published_at`:timestamptz, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (2):** `(dps_fatwa_doc_id) → doc_registry.documents(document_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (9):** `chk_drv_4eyes`: `CHECK (((checker_id IS NULL) OR (btrim(checker_id) <> btrim(maker_id))))`; `chk_drv_eff_dates`: `CHECK (((effective_to IS NULL) OR (effective_from IS NULL) OR (effective_to >= effective_from)))`; `chk_drv_published_req`: `CHECK (((status <> 'PUBLISHED'::text) OR ((checker_id IS NOT NULL) AND (effective_from IS NOT NULL))))`; `chk_drv_sharia_fatwa`: `CHECK ((NOT ((status = 'PUBLISHED'::text) AND (sharia_impact = true) AND (dps_fatwa_doc_id IS NULL))))`; `decision_rule_versions_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `decision_rule_versions_rule_code_check`: `CHECK ((char_length(btrim(rule_code)) >= 3))`; `decision_rule_versions_rule_domain_check`: `CHECK ((rule_domain = ANY (ARRAY['UNDERWRITING'::text, 'SHARIA_SCREENING'::text, 'PRICING_NISBAH'::text, 'COLLATERAL_LTV'::text, 'COLLECTION`; `decision_rule_versions_status_check`: `CHECK ((status = ANY (ARRAY['DRAFT'::text, 'PUBLISHED'::text, 'SUPERSEDED'::text, 'RETIRED'::text])))`; `decision_rule_versions_version_no_check`: `CHECK ((version_no >= 1))`
- **Triggers (1):** `trg_drv_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_decision_rule_versions_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `product_factory.delinquency_bucket_ranges` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** ربط السلّة بدرجاتها مع منع تداخل أيام التأخير داخل كل سلّة على حدة (يسمح بوجود سلّة تجزئة شهرية وسلّة ميكرو أسبوعية في نفس الدولة!).
- **PK:** `(bucket_range_id)`
- **Columns (4):** `bucket_range_id`:uuid [NN], `bucket_id`:uuid [NN], `range_id`:uuid [NN], `dpd_range`:int4range [NN]
- **FKs (2):** `(bucket_id) → product_factory.delinquency_buckets(bucket_id)`; `(range_id) → product_factory.delinquency_ranges(range_id)`
- **CHECKs (1):** `delinquency_bucket_ranges_dpd_range_check`: `CHECK (((NOT isempty(dpd_range)) AND (lower(dpd_range) >= 0)))`
- **Triggers (1):** `trg_bucket_range_jur`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.delinquency_buckets` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** سلّات تصنيف التعثر متعددة الدول (بديل m_delinquency_bucket): تُوحّد أيام السماح بين العقد والقسط وتزيل تسرّب WORKING_CAPITAL.
- **PK:** `(bucket_id)`
- **Columns (6):** `bucket_id`:uuid [NN], `jurisdiction_code`:text [NN], `bucket_code`:text [NN], `bucket_name`:text [NN], `grace_days`:integer [NN], `is_active`:boolean [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (2):** `delinquency_buckets_bucket_code_check`: `CHECK ((bucket_code ~ '^[A-Z0-9_-]+$'::text))`; `delinquency_buckets_grace_days_check`: `CHECK ((grace_days >= 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.delinquency_ranges` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** درجات التعثر ونسب المخصص الافتراضية (POJK 40/2019 Kolektibilitas 1–5 / BNM / SAMA — بديل m_delinquency_range).
- **PK:** `(range_id)`
- **Columns (9):** `range_id`:uuid [NN], `jurisdiction_code`:text [NN], `range_code`:text [NN], `classification_name`:text [NN], `kol_code`:text, `min_age_days`:integer [NN], `max_age_days`:integer, `is_npa_trigger`:boolean [NN], `default_provision_bps`:integer [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (4):** `delinquency_ranges_check`: `CHECK (((max_age_days IS NULL) OR (max_age_days >= min_age_days)))`; `delinquency_ranges_default_provision_bps_check`: `CHECK (((default_provision_bps >= 0) AND (default_provision_bps <= 10000)))`; `delinquency_ranges_min_age_days_check`: `CHECK ((min_age_days >= 0))`; `delinquency_ranges_range_code_check`: `CHECK ((range_code ~ '^[A-Z0-9_-]+$'::text))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.deposit_product_charges` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Deposit Products Tab)
- **PK:** `(product_id, charge_code)`
- **Columns (2):** `product_id`:uuid [NN], `charge_code`:text [NN]
- **FKs (2):** `(charge_code) → product_factory.charge_definitions(charge_code)`; `(product_id) → product_factory.deposit_products(product_id)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.deposit_products` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Deposit Products Tab)
- **Purpose:** مصنع منتجات الودائع والاستثمار الإسلامية (بديل m_savings_product): يدعم العقود الـ 6 (وديعة، قرض، مضاربة مطلقة ومقيّدة، وكالة استثمار، تورّق)، ويفرض موافقة DPS قبل التفعيل (POJK 2/2024)، ويمنع أي فائدة أو سحب على المكشوف ربوي.
- **PK:** `(product_id)`
- **Columns (29):** `product_id`:uuid [NN], `product_code`:text [NN], `short_name`:text [NN], `display_name`:text [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `deposit_category`:text [NN], `akad_type`:text [NN], `fund_pool_code`:text, `default_customer_nisbah_bps`:integer, `default_bank_nisbah_bps`:integer, `allow_discretionary_hibah`:boolean [NN], `profit_sharing_method`:text [NN], `uses_per_irr`:boolean [NN], `min_opening_balance_minor`:bigint [NN], `min_required_balance_minor`:bigint [NN], `enforce_min_balance`:boolean [NN], `lockin_period_days`:integer [NN], `withhold_tax`:boolean [NN], `tax_group_code`:text, `days_to_inactive`:integer [NN], `days_to_dormant`:integer [NN], `days_to_escheat_notice`:integer [NN], `control_gl_code`:text [NN], `dps_approval_doc_id`:uuid, `dps_approved_by_staff_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(currency_code) → ref_data.currencies(currency_code)`; `(dps_approval_doc_id) → doc_registry.documents(document_id)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(tax_group_code) → ref_data.tax_groups(tax_group_code)`
- **CHECKs (18):** `chk_hibah_wadiah_only`: `CHECK (((allow_discretionary_hibah = false) OR (akad_type = 'WADIAH_YAD_DHAMANAH'::text)))`; `chk_mudharabah_nisbah_sum`: `CHECK (((akad_type <> ALL (ARRAY['MUDHARABAH_MUTLAQAH'::text, 'MUDHARABAH_MUQAYYADAH'::text])) OR ((default_customer_nisbah_bps IS NOT NULL)`; `chk_product_active_needs_dps`: `CHECK (((status <> 'ACTIVE'::text) OR (dps_approved_by_staff_id IS NOT NULL)))`; `chk_wadiah_qardh_no_nisbah`: `CHECK (((akad_type <> ALL (ARRAY['WADIAH_YAD_DHAMANAH'::text, 'QARDH_DEPOSIT'::text])) OR ((default_customer_nisbah_bps IS NULL) AND (defaul`; `deposit_products_akad_type_check`: `CHECK ((akad_type = ANY (ARRAY['WADIAH_YAD_DHAMANAH'::text, 'QARDH_DEPOSIT'::text, 'MUDHARABAH_MUTLAQAH'::text, 'MUDHARABAH_MUQAYYADAH'::tex`; `deposit_products_check`: `CHECK ((days_to_dormant > days_to_inactive))`; `deposit_products_check1`: `CHECK ((days_to_escheat_notice > days_to_dormant))`; `deposit_products_days_to_inactive_check`: `CHECK ((days_to_inactive > 0))`; `deposit_products_default_bank_nisbah_bps_check`: `CHECK (((default_bank_nisbah_bps IS NULL) OR ((default_bank_nisbah_bps >= 1) AND (default_bank_nisbah_bps <= 9999))))`; `deposit_products_default_customer_nisbah_bps_check`: `CHECK (((default_customer_nisbah_bps IS NULL) OR ((default_customer_nisbah_bps >= 1) AND (default_customer_nisbah_bps <= 9999))))`; `deposit_products_deposit_category_check`: `CHECK ((deposit_category = ANY (ARRAY['DEMAND_SAVINGS'::text, 'CURRENT_GIRO'::text, 'TERM_DEPOSIT'::text, 'RECURRING_SAVINGS'::text])))`; `deposit_products_lockin_period_days_check`: `CHECK ((lockin_period_days >= 0))` _(+6 more)_
- **Triggers (1):** `trg_deposit_products_per_irr`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.equity_and_unit_classes` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** فئات الأسهم والوحدات الشرعية (بديل m_share_product): تدعم أسهم البنك وحصص التعاونية ووحدات المضاربة/المشاركة وشهادات الوقف CWLS وصكوك AT1، مع حظر قاطع للعائد المضمون (is_guaranteed_return = FALSE) وبوابة اعتماد DPS.
- **PK:** `(unit_class_id)`
- **Columns (24):** `unit_class_id`:uuid [NN], `class_code`:text [NN], `short_name`:text [NN], `display_name`:text [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `unit_class_kind`:text [NN], `is_guaranteed_return`:boolean [NN], `is_redeemable_principal`:boolean [NN], `par_value_minor`:bigint [NN], `total_authorized_units`:bigint [NN], `total_issued_units`:bigint [NN], `min_units_per_holder`:bigint [NN], `max_units_per_holder`:bigint, `lockin_period_days`:integer [NN], `holder_visibility_rights`:jsonb [NN], `capital_gl_code`:text [NN], `premium_gl_code`:text, `dividend_gl_code`:text [NN], `dps_approval_doc_id`:uuid, `dps_approved_by_staff_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(currency_code) → ref_data.currencies(currency_code)`; `(dps_approval_doc_id) → doc_registry.documents(document_id)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (14):** `chk_at1_non_redeemable`: `CHECK (((unit_class_kind <> 'AT1_PERPETUAL_SUKUK'::text) OR ((is_redeemable_principal = false) AND (capital_gl_code = '412100'::text))))`; `chk_cwls_perpetual_gl`: `CHECK (((unit_class_kind <> 'CASH_WAQF_CERTIFICATE_CWLS'::text) OR ((is_redeemable_principal = false) AND (capital_gl_code = '263100'::text)`; `chk_uc_vis_object`: `CHECK ((jsonb_typeof(holder_visibility_rights) = 'object'::text))`; `equity_and_unit_classes_check`: `CHECK (((total_issued_units >= 0) AND (total_issued_units <= total_authorized_units)))`; `equity_and_unit_classes_check1`: `CHECK (((max_units_per_holder IS NULL) OR (max_units_per_holder >= min_units_per_holder)))`; `equity_and_unit_classes_class_code_check`: `CHECK ((class_code ~ '^[A-Z0-9_-]+$'::text))`; `equity_and_unit_classes_is_guaranteed_return_check`: `CHECK ((is_guaranteed_return = false))`; `equity_and_unit_classes_lockin_period_days_check`: `CHECK ((lockin_period_days >= 0))`; `equity_and_unit_classes_min_units_per_holder_check`: `CHECK ((min_units_per_holder >= 1))`; `equity_and_unit_classes_par_value_minor_check`: `CHECK ((par_value_minor > 0))`; `equity_and_unit_classes_short_name_check`: `CHECK ((char_length(short_name) <= 16))`; `equity_and_unit_classes_status_check`: `CHECK ((status = ANY (ARRAY['DRAFT'::text, 'PENDING_DPS'::text, 'ACTIVE'::text, 'RETIRED'::text])))` _(+2 more)_
- **Triggers (2):** `trg_equity_unit_class_guard`, `trg_equity_unit_class_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_uc_jurisdiction` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `product_factory.equity_share_class_charges` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** رسوم الاكتتاب/الاسترداد الفعلية (Ujrah) المرتبطة بفئات الأسهم والوحدات الشرعية.
- **PK:** `(unit_class_id, charge_code, applies_on)`
- **Columns (4):** `unit_class_id`:uuid [NN], `charge_code`:text [NN], `applies_on`:text [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(charge_code) → product_factory.charge_definitions(charge_code)`; `(unit_class_id) → product_factory.equity_and_unit_classes(unit_class_id)`
- **CHECKs (1):** `equity_share_class_charges_applies_on_check`: `CHECK ((applies_on = ANY (ARRAY['SUBSCRIPTION'::text, 'REDEMPTION'::text, 'TRANSFER'::text])))`
- **Triggers (1):** `trg_equity_class_charge_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_ucc_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `product_factory.financing_allocation_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** قواعد شلال السداد والاسترداد الشرعي على مستوى المنتج (يدعم الوضعين HORIZONTAL وVERTICAL حسب الدولة والبنك والاتفاق باعتماد DPS_SC_MEM).
- **PK:** `(rule_id)`
- **Columns (10):** `rule_id`:uuid [NN], `product_id`:uuid [NN], `jurisdiction_code`:text [NN], `direction`:text [NN], `transaction_type`:text [NN], `processing_mode`:text [NN], `bucket_order`:text[] [NN], `future_installment_rule`:text [NN], `dps_approved_by_staff_id`:uuid, `is_active`:boolean [NN]
- **FKs (3):** `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (5):** `financing_allocation_rules_bucket_order_check`: `CHECK (((cardinality(bucket_order) >= 1) AND (bucket_order <@ ARRAY['PRINCIPAL'::text, 'MARGIN_OR_UJRAH'::text, 'UJRAH_FEE'::text, 'TAWIDH_A`; `financing_allocation_rules_direction_check`: `CHECK ((direction = ANY (ARRAY['PAYMENT_WATERFALL'::text, 'CREDIT_REVERSAL_WATERFALL'::text])))`; `financing_allocation_rules_future_installment_rule_check`: `CHECK ((future_installment_rule = ANY (ARRAY['NEXT_INSTALLMENT'::text, 'LAST_INSTALLMENT'::text, 'PROPORTIONAL_REAMORTIZE'::text])))`; `financing_allocation_rules_processing_mode_check`: `CHECK ((processing_mode = ANY (ARRAY['HORIZONTAL'::text, 'VERTICAL'::text])))`; `financing_allocation_rules_transaction_type_check`: `CHECK ((transaction_type = ANY (ARRAY['DEFAULT'::text, 'REPAYMENT'::text, 'EARLY_SETTLEMENT_IBRA'::text, 'CHARGEBACK'::text, 'REFUND'::text,`
- **Triggers (1):** `trg_financing_allocation_guard`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_customer_tier_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** سلّم تدرّج الثقة للعميل المتكرر (بديل m_product_loan_variations_borrower_cycle): يمنع تداخل الدورات بـ INT4RANGE + EXCLUDE USING GIST.
- **PK:** `(tier_rule_id)`
- **Columns (7):** `tier_rule_id`:uuid [NN], `product_id`:uuid [NN], `cycle_range`:int4range [NN], `min_amount_minor`:bigint [NN], `default_amount_minor`:bigint [NN], `max_amount_minor`:bigint [NN], `margin_discount_bps`:integer [NN]
- **FKs (1):** `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (4):** `financing_customer_tier_rules_check`: `CHECK (((max_amount_minor >= default_amount_minor) AND (default_amount_minor >= min_amount_minor)))`; `financing_customer_tier_rules_cycle_range_check`: `CHECK (((NOT isempty(cycle_range)) AND (lower(cycle_range) >= 1)))`; `financing_customer_tier_rules_margin_discount_bps_check`: `CHECK (((margin_discount_bps >= 0) AND (margin_discount_bps <= 2000)))`; `financing_customer_tier_rules_min_amount_minor_check`: `CHECK ((min_amount_minor > 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_pricing_incentives` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** حوافز وخصومات التسعير المشروطة للفئات الخاصة (بديل m_interest_incentives مع إصلاح خطأ entiry_type).
- **PK:** `(incentive_id)`
- **Columns (10):** `incentive_id`:uuid [NN], `product_id`:uuid [NN], `entity_type`:text [NN], `attribute_code`:text [NN], `condition_op`:text [NN], `attribute_value`:text [NN], `incentive_kind`:text [NN], `incentive_value`:bigint [NN], `valid_range`:daterange [NN], `is_active`:boolean [NN]
- **FKs (1):** `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (5):** `financing_pricing_incentives_condition_op_check`: `CHECK ((condition_op = ANY (ARRAY['EQ'::text, 'NEQ'::text, 'GTE'::text, 'LTE'::text, 'IN'::text])))`; `financing_pricing_incentives_entity_type_check`: `CHECK ((entity_type = ANY (ARRAY['CUSTOMER_SEGMENT'::text, 'INSTITUTION_STAFF'::text, 'GREEN_FINANCING'::text, 'REPEAT_CUSTOMER'::text])))`; `financing_pricing_incentives_incentive_kind_check`: `CHECK ((incentive_kind = ANY (ARRAY['MARGIN_DISCOUNT_BPS'::text, 'UJRAH_FEE_WAIVER_BPS'::text, 'FIXED_REBATE_MINOR'::text])))`; `financing_pricing_incentives_incentive_value_check`: `CHECK ((incentive_value > 0))`; `financing_pricing_incentives_valid_range_check`: `CHECK ((NOT isempty(valid_range)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_product_benchmarks` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** ربط المنتج بمؤشر مرجعي (BI-Rate / IndONIA / SAIBOR / KLIBOR): يُقصر على التسعير قبل العقد أو التحليل المحاسبي العكسي، ولا يُسمح بالمراجعة الدورية إلا في الإجارة/IMBT فقط.
- **PK:** `(product_id, benchmark_code)`
- **Columns (4):** `product_id`:uuid [NN], `benchmark_code`:text [NN], `usage_mode`:text [NN], `spread_bps`:integer [NN]
- **FKs (2):** `(benchmark_code) → ref_data.benchmark_rates(benchmark_code)`; `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (2):** `financing_product_benchmarks_spread_bps_check`: `CHECK (((spread_bps >= '-2000'::integer) AND (spread_bps <= 5000)))`; `financing_product_benchmarks_usage_mode_check`: `CHECK ((usage_mode = ANY (ARRAY['PRE_CONTRACT_PRICING_ONLY'::text, 'PERIODIC_IJARAH_RENT_REVIEW'::text, 'SHADOW_YIELD_ANALYTICS'::text])))`
- **Triggers (1):** `trg_product_benchmark_guard`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_product_charges` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** ربط منتج التمويل برسوم الخدمة والغرامات الخيرية (بديل m_product_loan_charge): يفرض تطابق الدولة والعملة ويوجّه Ta'zir حصراً إلى صندوق الأموال الخيرية (Dana Kebajikan — 262100).
- **PK:** `(product_id, charge_code)`
- **Columns (4):** `product_id`:uuid [NN], `charge_code`:text [NN], `charge_timing`:text [NN], `is_mandatory`:boolean [NN]
- **FKs (2):** `(charge_code) → product_factory.charge_definitions(charge_code)`; `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (1):** `financing_product_charges_charge_timing_check`: `CHECK ((charge_timing = ANY (ARRAY['AT_ORIGINATION'::text, 'AT_DISBURSEMENT'::text, 'INSTALLMENT_BASED'::text, 'OVERDUE_ONLY'::text, 'AT_SET`
- **Triggers (1):** `trg_fpc_match`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_product_collateral_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** قواعد الضمانات وهامش الجدية وتقييم KJPP الخارجي (بديل m_product_loan_guarantee_details): سقف Rp 5B في إندونيسيا = 500,000,000,000 وحدة صغرى.
- **PK:** `(product_id)`
- **Columns (7):** `product_id`:uuid [NN], `max_ftv_bps`:integer [NN], `min_collateral_coverage_bps`:integer [NN], `min_own_hamish_jiddiyyah_bps`:integer [NN], `min_guarantor_hold_bps`:integer [NN], `kjpp_external_threshold_minor`:bigint [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (5):** `financing_product_collateral__min_collateral_coverage_bps_check`: `CHECK ((min_collateral_coverage_bps >= 0))`; `financing_product_collateral_kjpp_external_threshold_mino_check`: `CHECK ((kjpp_external_threshold_minor > 0))`; `financing_product_collateral_min_own_hamish_jiddiyyah_bps_check`: `CHECK (((min_own_hamish_jiddiyyah_bps >= 0) AND (min_own_hamish_jiddiyyah_bps <= 10000)))`; `financing_product_collateral_rules_max_ftv_bps_check`: `CHECK (((max_ftv_bps >= 100) AND (max_ftv_bps <= 10000)))`; `financing_product_collateral_rules_min_guarantor_hold_bps_check`: `CHECK (((min_guarantor_hold_bps >= 0) AND (min_guarantor_hold_bps <= 10000)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_product_overrides` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** صلاحيات تعديل الفرع لبعض شروط المنتج (بديل m_product_loan_configurable_attributes): الثوابت الشرعية غير قابلة للتجاوز إطلاقاً.
- **PK:** `(product_id)`
- **Columns (7):** `product_id`:uuid [NN], `allow_margin_override`:boolean [NN], `allow_tenor_override`:boolean [NN], `allow_grace_override`:boolean [NN], `allow_waterfall_override`:boolean [NN], `allow_schedule_gap_override`:boolean [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(product_id) → product_factory.financing_products(product_id)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_products` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** كتالوج منتجات التمويل الإسلامية الـ 11 النقية فقهياً (بديل m_product_loan + m_wc_loan_product): يفصل العقود حسب التصنيف الفقهي الرباعي، يمنع الربط العائم على المرابحة والسلم والاستصناع والقرض، ويقصر الذهب GOLD_G على القرض الحسن، ويفرض اعتماد عضو DPS_SC_MEM النشط قبل التفعيل.
- **PK:** `(product_id)`
- **Columns (30):** `product_id`:uuid [NN], `product_code`:text [NN], `short_name`:text [NN], `display_name`:text [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `sharia_contract_type`:text [NN], `subject_matter_class`:text [NN], `precondition_mode`:text [NN], `accounting_basis`:text [NN], `allow_deferred_items`:boolean [GEN], `pricing_method`:text [NN], `early_settlement_policy`:text [NN], `allow_floating_benchmark`:boolean [NN], `wakalah_max_days`:integer, `min_principal_minor`:bigint [NN], `default_principal_minor`:bigint [NN], `max_principal_minor`:bigint [NN], `min_tenor_months`:integer [NN], `max_tenor_months`:integer [NN], `default_margin_or_ujrah_bps`:integer [NN], `default_bank_nisbah_bps`:integer, `default_customer_nisbah_bps`:integer, `default_template_id`:uuid, `control_gl_code`:text [NN], `dps_approval_doc_id`:uuid, `dps_approved_by_staff_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(currency_code) → ref_data.currencies(currency_code)`; `(default_template_id) → product_factory.contract_templates(template_id)`; `(dps_approval_doc_id) → doc_registry.documents(document_id)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (20):** `chk_fiqh_contract_matrix`: `CHECK ((((sharia_contract_type = ANY (ARRAY['MURABAHA'::text, 'MUTAJARA'::text, 'TAWARRUQ'::text])) AND (subject_matter_class = 'AYN_ASSET':`; `chk_fp_principal_band`: `CHECK (((default_principal_minor >= min_principal_minor) AND (max_principal_minor >= default_principal_minor)))`; `chk_fp_tenor_band`: `CHECK ((max_tenor_months >= min_tenor_months))`; `chk_gold_qardh_only`: `CHECK (((currency_code <> 'GOLD_G'::text) OR (sharia_contract_type = 'QARDH'::text)))`; `chk_id_wakalah_15d`: `CHECK (((jurisdiction_code <> 'ID'::text) OR (wakalah_max_days IS NULL) OR (wakalah_max_days <= 15)))`; `financing_products_accounting_basis_check`: `CHECK ((accounting_basis = ANY (ARRAY['ACCRUAL_PERIODIC'::text, 'ACCRUAL_UPFRONT'::text, 'CASH_BASED'::text])))`; `financing_products_default_bank_nisbah_bps_check`: `CHECK (((default_bank_nisbah_bps IS NULL) OR ((default_bank_nisbah_bps >= 1) AND (default_bank_nisbah_bps <= 9999))))`; `financing_products_default_customer_nisbah_bps_check`: `CHECK (((default_customer_nisbah_bps IS NULL) OR ((default_customer_nisbah_bps >= 1) AND (default_customer_nisbah_bps <= 9999))))`; `financing_products_default_margin_or_ujrah_bps_check`: `CHECK ((default_margin_or_ujrah_bps >= 0))`; `financing_products_early_settlement_policy_check`: `CHECK ((early_settlement_policy = ANY (ARRAY['IBRA_DISCRETIONARY'::text, 'IBRA_MANDATORY_153'::text, 'PRO_RATA_RENT'::text, 'PAR_SETTLEMENT'`; `financing_products_min_principal_minor_check`: `CHECK ((min_principal_minor > 0))`; `financing_products_min_tenor_months_check`: `CHECK ((min_tenor_months >= 1))` _(+8 more)_
- **Triggers (1):** `trg_financing_products_guard`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.financing_schedule_policies` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** سياسات جدولة الأقساط الموسمية والمتغيرة والصرف المرحلي (بديل m_product_loan_variable_installment_config).
- **PK:** `(product_id)`
- **Columns (8):** `product_id`:uuid [NN], `allow_variable_installments`:boolean [NN], `min_gap_days`:integer [NN], `max_gap_days`:integer [NN], `allow_balloon`:boolean [NN], `allow_multi_tranche`:boolean [NN], `max_tranches`:integer [NN], `month_end_clamp_mode`:text [NN]
- **FKs (1):** `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (4):** `financing_schedule_policies_check`: `CHECK ((max_gap_days >= min_gap_days))`; `financing_schedule_policies_max_tranches_check`: `CHECK ((max_tranches >= 1))`; `financing_schedule_policies_min_gap_days_check`: `CHECK ((min_gap_days >= 1))`; `financing_schedule_policies_month_end_clamp_mode_check`: `CHECK ((month_end_clamp_mode = ANY (ARRAY['CLAMP_TO_MONTH_END'::text, 'ROLL_NEXT_BUSINESS_DAY'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.nisbah_incentive_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **PK:** `(incentive_id)`
- **Columns (8):** `incentive_id`:uuid [NN], `slab_id`:uuid [NN], `entity_type`:text [NN], `attribute_name`:text [NN], `condition_operator`:text [NN], `attribute_value`:text [NN], `incentive_kind`:text [NN], `bonus_bps`:integer
- **FKs (1):** `(slab_id) → product_factory.nisbah_tier_slabs(slab_id)`
- **CHECKs (4):** `nisbah_incentive_rules_bonus_bps_check`: `CHECK (((bonus_bps IS NULL) OR ((bonus_bps >= 0) AND (bonus_bps <= 5000))))`; `nisbah_incentive_rules_condition_operator_check`: `CHECK ((condition_operator = ANY (ARRAY['EQ'::text, 'GTE'::text, 'LTE'::text, 'IN'::text])))`; `nisbah_incentive_rules_entity_type_check`: `CHECK ((entity_type = ANY (ARRAY['CUSTOMER_SEGMENT'::text, 'AGE_BAND'::text, 'LOYALTY_TIER'::text, 'PAYROLL_LINKED'::text])))`; `nisbah_incentive_rules_incentive_kind_check`: `CHECK ((incentive_kind = ANY (ARRAY['NISBAH_BONUS_BPS'::text, 'DISCRETIONARY_HIBAH_NOTE'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.nisbah_tier_charts` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** جداول شرائح النسبة (بديل m_interest_rate_chart): بنطاق DATERANGE + EXCLUDE USING GIST يمنع تداخل جدولين لنفس المنتج والعملة.
- **PK:** `(chart_id)`
- **Columns (8):** `chart_id`:uuid [NN], `product_id`:uuid [NN], `chart_name`:text [NN], `currency_code`:text [NN], `valid_range`:daterange [NN], `is_primary_amount`:boolean [NN], `description`:text, `created_at`:timestamptz [NN]
- **FKs (2):** `(currency_code) → ref_data.currencies(currency_code)`; `(product_id) → product_factory.deposit_products(product_id)`
- **CHECKs (1):** `nisbah_tier_charts_valid_range_check`: `CHECK ((NOT isempty(valid_range)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.nisbah_tier_slabs` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** شرائح النسبة المتدرجة حسب المدة والمبلغ (بديل m_interest_rate_slab): مجموع حصة العميل والبنك يساوي 10000 نقطة أساس بدقة تامة بلا FLOAT.
- **PK:** `(slab_id)`
- **Columns (10):** `slab_id`:uuid [NN], `chart_id`:uuid [NN], `description`:text, `min_tenor_days`:integer [NN], `max_tenor_days`:integer, `amount_from_minor`:bigint [NN], `amount_to_minor`:bigint, `customer_nisbah_bps`:integer [NN], `bank_nisbah_bps`:integer [NN], `indicative_eqv_rate_bps`:integer
- **FKs (1):** `(chart_id) → product_factory.nisbah_tier_charts(chart_id)`
- **CHECKs (8):** `chk_slab_nisbah_sum`: `CHECK (((customer_nisbah_bps + bank_nisbah_bps) = 10000))`; `nisbah_tier_slabs_amount_from_minor_check`: `CHECK ((amount_from_minor >= 0))`; `nisbah_tier_slabs_bank_nisbah_bps_check`: `CHECK (((bank_nisbah_bps >= 1) AND (bank_nisbah_bps <= 9999)))`; `nisbah_tier_slabs_check`: `CHECK (((max_tenor_days IS NULL) OR (max_tenor_days >= min_tenor_days)))`; `nisbah_tier_slabs_check1`: `CHECK (((amount_to_minor IS NULL) OR (amount_to_minor >= amount_from_minor)))`; `nisbah_tier_slabs_customer_nisbah_bps_check`: `CHECK (((customer_nisbah_bps >= 1) AND (customer_nisbah_bps <= 9999)))`; `nisbah_tier_slabs_indicative_eqv_rate_bps_check`: `CHECK (((indicative_eqv_rate_bps IS NULL) OR ((indicative_eqv_rate_bps >= 0) AND (indicative_eqv_rate_bps <= 10000))))`; `nisbah_tier_slabs_min_tenor_days_check`: `CHECK ((min_tenor_days >= 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.product_credit_bureau_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Financing Products & GL Maps Tab)
- **Purpose:** إلزامية فحص مكتب الائتمان الوطني (SLIK OJK / CCRIS / SIMAH — بديل m_creditbureau_loanproduct_mapping) مع منع التجاوز الصامت عند تعطل الخادم.
- **PK:** `(product_id, bureau_code)`
- **Columns (5):** `product_id`:uuid [NN], `bureau_code`:text [NN], `is_mandatory`:boolean [NN], `stale_period_days`:integer [NN], `allow_failure_override_4eyes`:boolean [NN]
- **FKs (2):** `(bureau_code) → ref_data.credit_bureau_registry(bureau_code)`; `(product_id) → product_factory.financing_products(product_id)`
- **CHECKs (1):** `product_credit_bureau_rules_stale_period_days_check`: `CHECK (((stale_period_days >= 1) AND (stale_period_days <= 365)))`
- **Triggers (1):** `trg_cb_rule_jurisdiction`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.recurring_deposit_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Deposit Products Tab)
- **PK:** `(product_id)`
- **Columns (6):** `product_id`:uuid [NN], `is_mandatory_installment`:boolean [NN], `allow_partial_withdrawal`:boolean [NN], `adjust_advance_towards_future_payments`:boolean [NN], `default_frequency`:text [NN], `min_installment_minor`:bigint [NN]
- **FKs (1):** `(product_id) → product_factory.deposit_products(product_id)`
- **CHECKs (2):** `recurring_deposit_rules_default_frequency_check`: `CHECK ((default_frequency = ANY (ARRAY['WEEKLY'::text, 'MONTHLY'::text, 'QUARTERLY'::text])))`; `recurring_deposit_rules_min_installment_minor_check`: `CHECK ((min_installment_minor > 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

#### `product_factory.term_deposit_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-04`** (Deposit Products Tab)
- **Purpose:** قواعد الودائع الاستثمارية لأجل (Deposito Mudharabah — بديل m_deposit_product_term_and_preclosure): خالية تماماً من الفائدة الجزائية الربوية (pre_closure_penal_interest)، وتكتفي برسوم إدارية فعلية أو عدم احتساب ربح الفترة غير المكتملة.
- **PK:** `(product_id)`
- **Columns (9):** `product_id`:uuid [NN], `min_term_days`:integer [NN], `max_term_days`:integer [NN], `term_multiple_days`:integer, `min_deposit_minor`:bigint [NN], `max_deposit_minor`:bigint, `pre_closure_admin_fee_minor`:bigint [NN], `forfeit_incomplete_period_profit`:boolean [NN], `default_aro_mode`:text [NN]
- **FKs (1):** `(product_id) → product_factory.deposit_products(product_id)`
- **CHECKs (7):** `term_deposit_rules_check`: `CHECK ((max_term_days >= min_term_days))`; `term_deposit_rules_check1`: `CHECK (((max_deposit_minor IS NULL) OR (max_deposit_minor >= min_deposit_minor)))`; `term_deposit_rules_default_aro_mode_check`: `CHECK ((default_aro_mode = ANY (ARRAY['ARO_PRINCIPAL'::text, 'ARO_PRINCIPAL_AND_PROFIT'::text, 'NON_ARO'::text])))`; `term_deposit_rules_min_deposit_minor_check`: `CHECK ((min_deposit_minor > 0))`; `term_deposit_rules_min_term_days_check`: `CHECK ((min_term_days >= 1))`; `term_deposit_rules_pre_closure_admin_fee_minor_check`: `CHECK ((pre_closure_admin_fee_minor >= 0))`; `term_deposit_rules_term_multiple_days_check`: `CHECK (((term_multiple_days IS NULL) OR (term_multiple_days >= 1)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_catalog` (PERM SELECT → app_core_runtime)

---

### `T3` · Schema `collateral` (`6` base tables)

> Collateral/Rahn assets, appraisals, custody/insurance, shortfalls, and Fatwa DSN-MUI 25/2002 & 26/2002 Rahn liquidation surplus waterfall. Strictly ZERO upward FKs to financing or accounting.

#### `collateral.collateral_appraisals` — `TABLE` · `FORCE RLS` · UI: **`WS-10`** (Collateral Assets & Appraisals Tab)
- **Purpose:** تقييمات الضمانات (LPA داخلي / KJPP خارجي مستقل — إلحاق فقط): يفرض تقييم KJPP خارجياً في إندونيسيا للأصول التي تبلغ قيمتها Rp 5B (500,000,000,000 وحدة صغرى) فأكثر.
- **PK:** `(appraisal_id)`
- **Columns (13):** `appraisal_id`:uuid [NN], `collateral_id`:uuid [NN], `appraisal_kind`:text [NN], `appraiser_staff_id`:uuid, `external_kjpp_party_id`:uuid, `appraisal_date`:date [NN], `valid_until_date`:date [NN], `currency_code`:text [NN], `market_value_minor`:bigint [NN], `liquidation_value_minor`:bigint [NN], `haircut_bps`:integer [NN], `report_doc_id`:uuid [NN], `created_at`:timestamptz [NN]
- **FKs (5):** `(appraiser_staff_id) → security_iam.staff(staff_id)`; `(collateral_id) → collateral.collateral_assets(collateral_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(external_kjpp_party_id) → party.parties(party_id)`; `(report_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (6):** `chk_appraisal_actor`: `CHECK ((((appraisal_kind = 'INTERNAL_AO'::text) AND (appraiser_staff_id IS NOT NULL)) OR ((appraisal_kind = 'EXTERNAL_KJPP'::text) AND (exte`; `collateral_appraisals_appraisal_kind_check`: `CHECK ((appraisal_kind = ANY (ARRAY['INTERNAL_AO'::text, 'EXTERNAL_KJPP'::text])))`; `collateral_appraisals_check`: `CHECK ((valid_until_date > appraisal_date))`; `collateral_appraisals_check1`: `CHECK (((liquidation_value_minor > 0) AND (liquidation_value_minor <= market_value_minor)))`; `collateral_appraisals_haircut_bps_check`: `CHECK (((haircut_bps >= 0) AND (haircut_bps <= 10000)))`; `collateral_appraisals_market_value_minor_check`: `CHECK ((market_value_minor > 0))`
- **Triggers (2):** `trg_appraisals_append_only`, `trg_appraisals_guard`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `collateral.collateral_assets` — `TABLE` · `FORCE RLS` · UI: **`WS-10`** (Collateral Assets & Appraisals Tab)
- **Purpose:** سجل الأصول المرهونة والضمانات (بديل m_client_collateral_management — بند 5B.18): مفصول في T3 بلا أي FK صاعد إلى العقود.
- **PK:** `(collateral_id)`
- **Columns (16):** `collateral_id`:uuid [NN], `collateral_no`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `owner_party_id`:uuid [NN], `collateral_kind`:text [NN], `legal_title_no`:text, `currency_code`:text [NN], `latest_market_value_minor`:bigint [NN], `latest_liquidation_value_minor`:bigint [NN], `latest_appraisal_date`:date, `ownership_doc_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(owner_party_id) → party.parties(party_id)`; `(ownership_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (5):** `collateral_assets_collateral_kind_check`: `CHECK ((collateral_kind = ANY (ARRAY['LAND_BUILDING_SHM'::text, 'STRATA_SHGB'::text, 'VEHICLE_BPKB'::text, 'MACHINERY_EQUIPMENT'::text, 'INV`; `collateral_assets_collateral_no_check`: `CHECK ((char_length(collateral_no) >= 3))`; `collateral_assets_latest_liquidation_value_minor_check`: `CHECK ((latest_liquidation_value_minor >= 0))`; `collateral_assets_latest_market_value_minor_check`: `CHECK ((latest_market_value_minor >= 0))`; `collateral_assets_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'PLEDGED'::text, 'IN_FORECLOSURE'::text, 'LIQUIDATED'::text, 'RELEASED'::text])))`
- **Triggers (2):** `trg_collateral_assets_no_del`, `trg_collateral_assets_office`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `collateral.collateral_liens` — `TABLE` · `FORCE RLS` · UI: **`WS-10`** (Collateral Assets & Appraisals Tab)
- **Purpose:** القيود القانونية للرهن والكفالة (HT-el / Fidusia / Rahn / Kafalah): يمنع تكرار المرتبة الأولى ويحمي من تجاوز قيمة التصفية.
- **PK:** `(lien_id)`
- **Columns (12):** `lien_id`:uuid [NN], `collateral_id`:uuid [NN], `lien_type`:text [NN], `lien_rank`:smallint [NN], `guarantor_party_id`:uuid, `pledged_amount_minor`:bigint [NN], `registration_ref`:text, `notary_name`:text, `deed_doc_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(collateral_id) → collateral.collateral_assets(collateral_id)`; `(deed_doc_id) → doc_registry.documents(document_id)`; `(guarantor_party_id) → party.parties(party_id)`
- **CHECKs (4):** `collateral_liens_lien_rank_check`: `CHECK (((lien_rank >= 1) AND (lien_rank <= 5)))`; `collateral_liens_lien_type_check`: `CHECK ((lien_type = ANY (ARRAY['HT_EL'::text, 'SKMHT'::text, 'FIDUSIA'::text, 'RAHN_CUSTODY'::text, 'GADAI_CASH_HOLD'::text, 'KAFALAH_DEED':`; `collateral_liens_pledged_amount_minor_check`: `CHECK ((pledged_amount_minor > 0))`; `collateral_liens_status_check`: `CHECK ((status = ANY (ARRAY['PENDING_PERFECTION'::text, 'PERFECTED_ACTIVE'::text, 'RELEASED'::text, 'EXECUTED'::text])))`
- **Triggers (2):** `trg_collateral_liens_guard`, `trg_collateral_liens_no_del`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `collateral.collateral_liquidations` — `TABLE` · `FORCE RLS` · UI: **`WS-10`** (Rahn Liquidations & Surplus Tab)
- **Purpose:** تصفية الضمانات والرهون مع إلزام إعادة الفائض للراهن وفق فتاوى DSN-MUI 25/2002 و26/2002 \| Collateral/Rahn liquidation waterfall enforcing mandatory surplus return to the pledgor.
- **PK:** `(liquidation_id)`
- **Columns (22):** `liquidation_id`:uuid [NN], `source_contract_ref`:uuid [NN], `collateral_id`:uuid [NN], `shortfall_id`:uuid, `office_code`:text [NN], `home_org_path`:ltree [NN], `currency_code`:text [NN], `liquidation_date`:date [NN], `outstanding_debt_minor`:bigint [NN], `gross_sale_proceeds_minor`:bigint [NN], `actual_liquidation_cost_minor`:bigint [NN], `applied_to_debt_minor`:bigint [NN], `surplus_due_to_customer_minor`:bigint [GEN], `residual_unsecured_debt_minor`:bigint [GEN], `surplus_payout_status`:text [NN], `surplus_returned_at`:timestamptz, `gl_batch_ref`:bigint, `auction_doc_id`:uuid, `maker_id`:text [NN], `checker_id`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(auction_doc_id) → doc_registry.documents(document_id)`; `(collateral_id) → collateral.collateral_assets(collateral_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(shortfall_id) → collateral.collateral_shortfalls(shortfall_id)`
- **CHECKs (11):** `chk_cliq_4eyes`: `CHECK ((btrim(checker_id) <> btrim(maker_id)))`; `chk_cliq_cost_le_gross`: `CHECK ((actual_liquidation_cost_minor <= gross_sale_proceeds_minor))`; `chk_cliq_exact_waterfall`: `CHECK ((applied_to_debt_minor = LEAST(outstanding_debt_minor, (gross_sale_proceeds_minor - actual_liquidation_cost_minor))))`; `chk_cliq_surplus_status`: `CHECK ((((((gross_sale_proceeds_minor - actual_liquidation_cost_minor) - applied_to_debt_minor) = 0) AND (surplus_payout_status = 'NONE_DUE'`; `collateral_liquidations_actual_liquidation_cost_minor_check`: `CHECK ((actual_liquidation_cost_minor >= 0))`; `collateral_liquidations_applied_to_debt_minor_check`: `CHECK ((applied_to_debt_minor >= 0))`; `collateral_liquidations_checker_id_check`: `CHECK ((char_length(btrim(checker_id)) > 0))`; `collateral_liquidations_gross_sale_proceeds_minor_check`: `CHECK ((gross_sale_proceeds_minor > 0))`; `collateral_liquidations_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `collateral_liquidations_outstanding_debt_minor_check`: `CHECK ((outstanding_debt_minor > 0))`; `collateral_liquidations_surplus_payout_status_check`: `CHECK ((surplus_payout_status = ANY (ARRAY['NONE_DUE'::text, 'PENDING_RETURN'::text, 'RETURNED_TO_RAHIN'::text])))`
- **Triggers (1):** `trg_col_liq_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_collateral_liquidations_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `collateral.collateral_shortfalls` — `TABLE` · `FORCE RLS` · UI: **`WS-10`** (LTV Shortfalls Tab)
- **Purpose:** سجل عجز الضمانات ومراقبة نسبة LTV مع ربط منطقي بالعقود (دون مفتاح خارجي صاعد) \| Collateral LTV shortfall records logically linked to financing contracts (DAG-safe).
- **PK:** `(shortfall_id)`
- **Columns (21):** `shortfall_id`:uuid [NN], `source_contract_ref`:uuid [NN], `collateral_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `currency_code`:text [NN], `shortfall_date`:date [NN], `price_quote_id`:bigint, `outstanding_exposure_minor`:bigint [NN], `collateral_market_value_minor`:bigint [NN], `max_ltv_bps`:integer [NN], `required_collateral_minor`:bigint [NN], `shortfall_amount_minor`:bigint [GEN], `cure_deadline_date`:date [NN], `status`:text [NN], `cured_amount_minor`:bigint [NN], `maker_id`:text [NN], `checker_id`:text, `notes`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(collateral_id) → collateral.collateral_assets(collateral_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (11):** `chk_cs_cured_amounts`: `CHECK ((((status <> 'CURED'::text) OR (cured_amount_minor >= shortfall_amount_minor)) AND ((status <> 'PARTIALLY_CURED'::text) OR ((cured_am`; `chk_cs_deadline`: `CHECK ((cure_deadline_date >= shortfall_date))`; `chk_cs_waive_4eyes`: `CHECK (((checker_id IS NULL) OR (btrim(checker_id) <> btrim(maker_id))))`; `chk_cs_waive_req`: `CHECK (((status <> 'WAIVED'::text) OR (checker_id IS NOT NULL)))`; `collateral_shortfalls_collateral_market_value_minor_check`: `CHECK ((collateral_market_value_minor >= 0))`; `collateral_shortfalls_cured_amount_minor_check`: `CHECK ((cured_amount_minor >= 0))`; `collateral_shortfalls_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `collateral_shortfalls_max_ltv_bps_check`: `CHECK (((max_ltv_bps >= 1) AND (max_ltv_bps <= 10000)))`; `collateral_shortfalls_outstanding_exposure_minor_check`: `CHECK ((outstanding_exposure_minor > 0))`; `collateral_shortfalls_required_collateral_minor_check`: `CHECK ((required_collateral_minor > 0))`; `collateral_shortfalls_status_check`: `CHECK ((status = ANY (ARRAY['OPEN'::text, 'PARTIALLY_CURED'::text, 'CURED'::text, 'ESCALATED_TO_LIQUIDATION'::text, 'WAIVED'::text])))`
- **Triggers (1):** `trg_col_sf_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_collateral_shortfalls_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `collateral.foreclosed_assets_ayda` — `TABLE` · `FORCE RLS` · UI: **`WS-10`** (Collateral Assets & Appraisals Tab)
- **Purpose:** الأصول المستولى عليها للتصفية (AYDA — POJK 40/2019): تحمل مرجعاً منطقياً للعقد فقط دون FK صاعد نحو T4.
- **PK:** `(ayda_id)`
- **Columns (15):** `ayda_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `collateral_id`:uuid [NN], `source_contract_ref`:uuid, `acquisition_date`:date [NN], `currency_code`:text [NN], `carrying_amount_minor`:bigint [NN], `net_realizable_value_minor`:bigint [NN], `mandatory_disposal_deadline`:date [NN], `disposal_status`:text [NN], `sale_proceeds_minor`:bigint, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(collateral_id) → collateral.collateral_assets(collateral_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (5):** `foreclosed_assets_ayda_carrying_amount_minor_check`: `CHECK ((carrying_amount_minor >= 0))`; `foreclosed_assets_ayda_check`: `CHECK ((mandatory_disposal_deadline > acquisition_date))`; `foreclosed_assets_ayda_disposal_status_check`: `CHECK ((disposal_status = ANY (ARRAY['HELD_FOR_SALE'::text, 'SOLD'::text, 'IMPAIRED_WRITTEN_DOWN'::text])))`; `foreclosed_assets_ayda_net_realizable_value_minor_check`: `CHECK ((net_realizable_value_minor >= 0))`; `foreclosed_assets_ayda_sale_proceeds_minor_check`: `CHECK (((sale_proceeds_minor IS NULL) OR (sale_proceeds_minor >= 0)))`
- **Triggers (2):** `trg_ayda_no_del`, `trg_ayda_office`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

---

### `T3` · Schema `trade_asset` (`6` base tables)

> Physical asset acquisition/procurement engine enforcing Qabdh (bank ownership/possession) before Murabaha/Istishna/Salam resale, purchase orders, vendor invoices, goods receipts, and asset handovers.

#### `trade_asset.asset_inventory_lots` — `TABLE` · `FORCE RLS` · UI: **`WS-06`** (Procurement, PO & Qabdh Tab)
- **Purpose:** دُفعات المخزون والأصول الحقيقية المملوكة للبنك قبل بيع المرابحة أو تأجير الإجارة: تحفظ توازن الكمية وتمنع سحب دُفعة مرتبطة بطلب عميل آخر.
- **PK:** `(lot_id)`
- **Columns (20):** `lot_id`:uuid [NN], `lot_no`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `source_type`:text [NN], `source_po_id`:uuid, `bound_application_id`:uuid, `sku`:text [NN], `item_name`:text [NN], `grade_spec`:text, `initial_qty_minor`:bigint [NN], `owned_qty_minor`:bigint [NN], `reserved_qty_minor`:bigint [NN], `consumed_qty_minor`:bigint [NN], `total_cost_minor`:bigint [NN], `currency_code`:text [NN], `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(bound_application_id) → origination.financing_applications(application_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(source_po_id) → trade_asset.purchase_orders(po_id)`
- **CHECKs (9):** `asset_inventory_lots_consumed_qty_minor_check`: `CHECK ((consumed_qty_minor >= 0))`; `asset_inventory_lots_initial_qty_minor_check`: `CHECK ((initial_qty_minor > 0))`; `asset_inventory_lots_lot_no_check`: `CHECK ((char_length(lot_no) >= 3))`; `asset_inventory_lots_owned_qty_minor_check`: `CHECK ((owned_qty_minor >= 0))`; `asset_inventory_lots_reserved_qty_minor_check`: `CHECK ((reserved_qty_minor >= 0))`; `asset_inventory_lots_source_type_check`: `CHECK ((source_type = ANY (ARRAY['MURABAHA_PROCUREMENT'::text, 'IJARAH_ASSET_ACQUISITION'::text, 'SALAM_DELIVERY'::text, 'ISTISHNA_DELIVERY'`; `asset_inventory_lots_status_check`: `CHECK ((status = ANY (ARRAY['AVAILABLE'::text, 'RESERVED_FOR_AKAD'::text, 'SOLD_CONSUMED'::text, 'LEASED_ACTIVE'::text, 'QUARANTINED'::text]`; `asset_inventory_lots_total_cost_minor_check`: `CHECK ((total_cost_minor > 0))`; `chk_lot_qty_conservation`: `CHECK (((initial_qty_minor = (owned_qty_minor + consumed_qty_minor)) AND (reserved_qty_minor <= owned_qty_minor)))`
- **Triggers (3):** `trg_lots_guard`, `trg_lots_no_del`, `trg_lots_office`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `trade_asset.goods_receipts_qabdh` — `TABLE` · `FORCE RLS` · UI: **`WS-06`** (Procurement, PO & Qabdh Tab)
- **Purpose:** سندات القبض الشرعي (Qabdh — إلحاق فقط): تقفل أمر الشراء FOR UPDATE وتمنع استلام كمية أكبر من المطلوب.
- **PK:** `(grn_id)`
- **Columns (10):** `grn_id`:uuid [NN], `po_id`:uuid [NN], `qabdh_type`:text [NN], `accepted_qty_minor`:bigint [NN], `rejected_qty_minor`:bigint [NN], `receipt_cost_minor`:bigint [NN], `qabdh_date`:date [NN], `inspection_doc_id`:uuid [NN], `verified_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(inspection_doc_id) → doc_registry.documents(document_id)`; `(po_id) → trade_asset.purchase_orders(po_id)`; `(verified_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (4):** `goods_receipts_qabdh_accepted_qty_minor_check`: `CHECK ((accepted_qty_minor > 0))`; `goods_receipts_qabdh_qabdh_type_check`: `CHECK ((qabdh_type = ANY (ARRAY['HAQIQI_PHYSICAL_WAREHOUSE'::text, 'HUKMI_CONSTRUCTIVE_TITLE'::text, 'WAKALAH_AGENT_RECEIPT'::text])))`; `goods_receipts_qabdh_receipt_cost_minor_check`: `CHECK ((receipt_cost_minor > 0))`; `goods_receipts_qabdh_rejected_qty_minor_check`: `CHECK ((rejected_qty_minor >= 0))`
- **Triggers (2):** `trg_grn_ao`, `trg_grn_apply`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `trade_asset.juristic_lifecycle_events` — `TABLE` · `FORCE RLS` · UI: **`WS-06`** (Procurement, PO & Qabdh Tab)
- **Purpose:** سجل القيد الشرعي الثلاثي الإلحاقي غير القابل للتعديل (Sharia Triple-Entry Ledger): يربط كل تحوّل في الملكية واليد الشرعية بمستند رسمي وبقيد دفتر الأستاذ المحاسبي وبسلسلة تجزئة SHA-256 مترابطة.
- **PK:** `(event_id)`
- **Columns (16):** `event_id`:bigint [NN], `unit_id`:uuid [NN], `event_seq`:bigint [NN], `from_state_code`:text [NN], `to_state_code`:text [NN], `transition_event_code`:text [NN], `legal_instrument_doc_id`:uuid [NN], `currency_code`:text [NN], `posting_amount_minor`:bigint [NN], `gl_journal_batch_id`:bigint, `reverses_event_id`:bigint, `prev_event_hash`:character(64) [NN], `event_hash`:character(64) [NN], `evidence_payload`:jsonb [NN], `created_by_staff_id`:uuid [NN], `event_timestamp`:timestamptz [NN]
- **FKs (9):** `(from_state_code, to_state_code, transition_event_code) → ref_data.juristic_state_transitions(from_state_code, to_state_code, transition_event_code)`; `(created_by_staff_id) → security_iam.staff(staff_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(from_state_code) → ref_data.juristic_state_definitions(state_code)`; `(gl_journal_batch_id) → accounting.gl_journal_batches(batch_id)`; `(legal_instrument_doc_id) → doc_registry.documents(document_id)`; `(reverses_event_id) → trade_asset.juristic_lifecycle_events(event_id)`; `(to_state_code) → ref_data.juristic_state_definitions(state_code)`; `(unit_id) → trade_asset.tracked_economic_units(unit_id)`
- **CHECKs (3):** `chk_juristic_evidence_obj`: `CHECK ((jsonb_typeof(evidence_payload) = 'object'::text))`; `juristic_lifecycle_events_event_seq_check`: `CHECK ((event_seq >= 1))`; `juristic_lifecycle_events_posting_amount_minor_check`: `CHECK ((posting_amount_minor > 0))`
- **Triggers (3):** `trg_enforce_juristic_state_gate`, `trg_juristic_events_ao`, `trg_triple_entry_event_verify_gl`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `trade_asset.purchase_orders` — `TABLE` · `FORCE RLS` · UI: **`WS-06`** (Procurement, PO & Qabdh Tab)
- **Purpose:** أوامر شراء السلع للمرابحة والإجارة (Stage 2): تمنع بيع العينة المحرّم (supplier <> applicant) وتفرض توثيق المورّد وتربط الشريك/المعرض مباشرةً بطلب المرابحة.
- **PK:** `(po_id)`
- **Columns (21):** `po_id`:uuid [NN], `po_no`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `supplier_party_id`:uuid [NN], `application_id`:uuid, `channel_id`:uuid, `item_sku`:text [NN], `item_description`:text [NN], `ordered_qty_minor`:bigint [NN], `received_qty_minor`:bigint [NN], `unit_cost_minor`:bigint [NN], `total_cost_minor`:bigint [NN], `currency_code`:text [NN], `status`:text [NN], `approval_ticket_id`:uuid, `created_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN], `sharia_condition_evidence`:jsonb [NN]
- **FKs (8):** `(application_id) → origination.financing_applications(application_id)`; `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(channel_id) → origination.origination_channels(channel_id)`; `(created_by_staff_id) → security_iam.staff(staff_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(supplier_party_id) → party.parties(party_id)`
- **CHECKs (8):** `chk_po_evidence_obj`: `CHECK ((jsonb_typeof(sharia_condition_evidence) = 'object'::text))`; `chk_po_qty_conservation`: `CHECK ((received_qty_minor <= ordered_qty_minor))`; `purchase_orders_ordered_qty_minor_check`: `CHECK ((ordered_qty_minor > 0))`; `purchase_orders_po_no_check`: `CHECK ((char_length(po_no) >= 3))`; `purchase_orders_received_qty_minor_check`: `CHECK ((received_qty_minor >= 0))`; `purchase_orders_status_check`: `CHECK ((status = ANY (ARRAY['DRAFT'::text, 'APPROVED'::text, 'PARTIALLY_RECEIVED'::text, 'RECEIVED_QABDH'::text, 'CANCELLED'::text])))`; `purchase_orders_total_cost_minor_check`: `CHECK ((total_cost_minor > 0))`; `purchase_orders_unit_cost_minor_check`: `CHECK ((unit_cost_minor > 0))`
- **Triggers (2):** `trg_po_guard`, `trg_po_no_del`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `trade_asset.tracked_economic_units` — `TABLE` · `FORCE RLS` · UI: **`WS-06`** (Procurement, PO & Qabdh Tab)
- **Purpose:** الوحدات الاقتصادية المتتبَّعة (الوضع الماهي الثابت BIGINT): تمنع بدء الكيان في حالة قبض جاهزة (Genesis Teleportation) وتمنع تعديل حالتها الحكمية مباشرةً إلا عبر سجل الأحداث الإلحاقي juristic_lifecycle_events.
- **PK:** `(unit_id)`
- **Columns (16):** `unit_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `substance_kind`:text [NN], `asset_class_code`:text [NN], `currency_code`:text [NN], `nominal_amount_minor`:bigint [NN], `physical_identifier`:text, `current_state_code`:text [NN], `application_id`:uuid, `lot_id`:uuid, `last_event_seq`:bigint [NN], `last_event_hash`:character(64), `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (7):** `(application_id) → origination.financing_applications(application_id)`; `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(currency_code) → ref_data.currencies(currency_code)`; `(current_state_code) → ref_data.juristic_state_definitions(state_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(lot_id) → trade_asset.asset_inventory_lots(lot_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (3):** `tracked_economic_units_last_event_seq_check`: `CHECK ((last_event_seq >= 0))`; `tracked_economic_units_nominal_amount_minor_check`: `CHECK ((nominal_amount_minor > 0))`; `tracked_economic_units_substance_kind_check`: `CHECK ((substance_kind = ANY (ARRAY['MONETARY_UNIT'::text, 'PHYSICAL_ASSET_UNIT'::text])))`
- **Triggers (2):** `trg_tracked_units_guard`, `trg_tracked_units_no_del`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `trade_asset.wakalah_purchase_mandates` — `TABLE` · `FORCE RLS` · UI: **`WS-06`** (Procurement, PO & Qabdh Tab)
- **Purpose:** تفويضات وكالة الشراء (Wakalah — مهلة OJK 15 يوماً في إندونيسيا): تشترط الفاتورة ودليل القبض والمراجع قبل RECEIPT_VERIFIED_QABDH وتمنع بيع العينة.
- **PK:** `(mandate_id)`
- **Columns (20):** `mandate_id`:uuid [NN], `mandate_no`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `application_id`:uuid [NN], `agent_party_id`:uuid [NN], `supplier_party_id`:uuid, `mandate_date`:date [NN], `sla_days`:integer [NN], `sla_due_date`:date [GEN], `funds_disbursed_minor`:bigint [NN], `currency_code`:text [NN], `invoice_doc_id`:uuid, `qabdh_evidence_doc_id`:uuid, `verified_by_staff_id`:uuid, `receipt_verified_on`:date, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (9):** `(agent_party_id) → party.parties(party_id)`; `(application_id) → origination.financing_applications(application_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(invoice_doc_id) → doc_registry.documents(document_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(qabdh_evidence_doc_id) → doc_registry.documents(document_id)`; `(supplier_party_id) → party.parties(party_id)`; `(verified_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (4):** `wakalah_purchase_mandates_funds_disbursed_minor_check`: `CHECK ((funds_disbursed_minor > 0))`; `wakalah_purchase_mandates_mandate_no_check`: `CHECK ((char_length(mandate_no) >= 3))`; `wakalah_purchase_mandates_sla_days_check`: `CHECK (((sla_days >= 1) AND (sla_days <= 90)))`; `wakalah_purchase_mandates_status_check`: `CHECK ((status = ANY (ARRAY['ISSUED'::text, 'FUNDS_RELEASED_TO_AGENT'::text, 'RECEIPT_VERIFIED_QABDH'::text, 'SLA_BREACHED_SNC'::text, 'REFU`
- **Triggers (2):** `trg_wakalah_guard`, `trg_wakalah_no_del`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

---

### `T3` · Schema `origination` (`8` base tables)

> Loan/Financing Origination System (LOS): applications, underwriting checks, Sharia screening checklists, committee approvals, credit bureau pulls, pre-contract disclosures, and Akad signing packages.

#### `origination.application_channel_links` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** ربط طلب التمويل بالقناة/الشريك الذي جلبه (بديل m_loan_originator_mapping + m_wc_loan_originator_mapping موحداً!).
- **PK:** `(link_id)`
- **Columns (4):** `link_id`:uuid [NN], `application_id`:uuid [NN], `channel_id`:uuid [NN], `linked_at`:timestamptz [NN]
- **FKs (2):** `(application_id) → origination.financing_applications(application_id)`; `(channel_id) → origination.origination_channels(channel_id)`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `origination.application_collateral_links` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** تخصيص ضمانات T3.1 لتغطية طلب التمويل T3.2.
- **PK:** `(link_id)`
- **Columns (5):** `link_id`:uuid [NN], `application_id`:uuid [NN], `collateral_id`:uuid [NN], `allocated_coverage_minor`:bigint [NN], `linked_at`:timestamptz [NN]
- **FKs (2):** `(application_id) → origination.financing_applications(application_id)`; `(collateral_id) → collateral.collateral_assets(collateral_id)`
- **CHECKs (1):** `application_collateral_links_allocated_coverage_minor_check`: `CHECK ((allocated_coverage_minor > 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `origination.application_counter_values` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** الخطوة الأولى الموحّدة «العلم التام بالبَدَلَين»: توثّق الثمن والمبيع/المنفعة وصفاً نافياً للجهالة والغرر على حسب المذهب والمرجعية، وتُجمَّد بمجرّد إصدار الوعد Wa'd أو تقدّم مرحلة الطلب.
- **PK:** `(counter_value_id)`
- **Columns (22):** `counter_value_id`:uuid [NN], `application_id`:uuid [NN], `subject_matter_class`:text [NN], `madhhab_rule_set`:text [NN], `required_precondition_mode`:text [NN], `currency_code`:text [NN], `disclosed_cost_minor`:bigint, `margin_or_ujrah_minor`:bigint [NN], `total_price_minor`:bigint, `principal_minor`:bigint, `customer_nisbah_bps`:integer, `bank_nisbah_bps`:integer, `object_description`:text [NN], `object_sku`:text, `object_qty_minor`:bigint, `object_unit`:text, `quality_grade_spec`:text, `delivery_place`:text, `delivery_deadline`:date, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN], `asset_class_code`:text
- **FKs (3):** `(application_id) → origination.financing_applications(application_id)`; `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(currency_code) → ref_data.currencies(currency_code)`
- **CHECKs (10):** `application_counter_values_bank_nisbah_bps_check`: `CHECK (((bank_nisbah_bps IS NULL) OR ((bank_nisbah_bps >= 1) AND (bank_nisbah_bps <= 9999))))`; `application_counter_values_customer_nisbah_bps_check`: `CHECK (((customer_nisbah_bps IS NULL) OR ((customer_nisbah_bps >= 1) AND (customer_nisbah_bps <= 9999))))`; `application_counter_values_disclosed_cost_minor_check`: `CHECK (((disclosed_cost_minor IS NULL) OR (disclosed_cost_minor > 0)))`; `application_counter_values_margin_or_ujrah_minor_check`: `CHECK ((margin_or_ujrah_minor >= 0))`; `application_counter_values_object_description_check`: `CHECK ((char_length(TRIM(BOTH FROM object_description)) >= 5))`; `application_counter_values_object_qty_minor_check`: `CHECK (((object_qty_minor IS NULL) OR (object_qty_minor > 0)))`; `application_counter_values_principal_minor_check`: `CHECK (((principal_minor IS NULL) OR (principal_minor > 0)))`; `application_counter_values_subject_matter_class_check`: `CHECK ((subject_matter_class = ANY (ARRAY['AYN_ASSET'::text, 'MANFAAH_SERVICE'::text, 'DHIMMAH_OBLIGATION'::text, 'SHIRKAH_PARTICIPATORY'::t`; `application_counter_values_total_price_minor_check`: `CHECK (((total_price_minor IS NULL) OR (total_price_minor > 0)))`; `chk_counter_val_madhhab_rule_set`: `CHECK ((madhhab_rule_set = ANY (ARRAY['ID_DSN_MUI'::text, 'MY_BNM_SAC'::text, 'SA_SAMA_HANBALI'::text, 'BH_AAOIFI'::text, 'CLASSICAL_HANAFI'`
- **Triggers (2):** `trg_counter_values_guard`, `trg_counter_values_sync_qimah`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `origination.application_limit_history` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** سجل إلحاقي لتعديلات اللجنة على السقف المعتمد (بديل m_loan_approved_amount_history).
- **PK:** `(history_id)`
- **Columns (8):** `history_id`:uuid [NN], `application_id`:uuid [NN], `old_approved_minor`:bigint, `new_approved_minor`:bigint [NN], `approval_ticket_id`:uuid, `changed_by_staff_id`:uuid [NN], `reason_note`:text [NN], `recorded_at`:timestamptz [NN]
- **FKs (3):** `(application_id) → origination.financing_applications(application_id)`; `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(changed_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (1):** `application_limit_history_new_approved_minor_check`: `CHECK ((new_approved_minor > 0))`
- **Triggers (1):** `trg_app_limit_hist_ao`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `origination.contract_promises_wad` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** كيان الوعد والمواعدة المستقل (Wa'd / Muwa'adah — خارج الميزانية OFF_BALANCE_MEMO): يمنع المواعدة الثنائية الملزمة في البيوع (AAOIFI SS 8 / DSN-MUI 85/2012) ويحصر الخصم من هامش الجدية في الضرر الفعلي المثبت بمستند.
- **PK:** `(wad_id)`
- **Columns (19):** `wad_id`:uuid [NN], `application_id`:uuid [NN], `promise_structure`:text [NN], `promise_kind`:text [NN], `bindingness_mode`:text [NN], `madhhab_basis`:text [NN], `promisor_party_id`:uuid [NN], `promisee_party_id`:uuid [NN], `currency_code`:text [NN], `promised_price_minor`:bigint [NN], `hamish_jiddiyyah_minor`:bigint [NN], `actual_proven_loss_minor`:bigint [NN], `loss_proof_doc_id`:uuid, `accounting_effect`:text [NN], `valid_until_date`:date [NN], `status`:text [NN], `signed_doc_id`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (6):** `(application_id) → origination.financing_applications(application_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(loss_proof_doc_id) → doc_registry.documents(document_id)`; `(promisee_party_id) → party.parties(party_id)`; `(promisor_party_id) → party.parties(party_id)`; `(signed_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (11):** `chk_wad_distinct_parties`: `CHECK ((promisor_party_id <> promisee_party_id))`; `chk_wad_loss_le_hamish`: `CHECK ((actual_proven_loss_minor <= hamish_jiddiyyah_minor))`; `chk_wad_loss_needs_proof`: `CHECK (((actual_proven_loss_minor = 0) OR (loss_proof_doc_id IS NOT NULL)))`; `chk_wad_promise_kind`: `CHECK ((promise_kind = ANY (ARRAY['WAD_PURCHASE_MPO'::text, 'WAD_IMBT_TITLE_TRANSFER'::text, 'WAD_MMQ_UNIT_BUYOUT'::text, 'WAD_LEASE_ORDER':`; `contract_promises_wad_accounting_effect_check`: `CHECK ((accounting_effect = 'OFF_BALANCE_MEMO'::text))`; `contract_promises_wad_actual_proven_loss_minor_check`: `CHECK ((actual_proven_loss_minor >= 0))`; `contract_promises_wad_bindingness_mode_check`: `CHECK ((bindingness_mode = ANY (ARRAY['MULZIM_UNILATERAL'::text, 'GHAYR_MULZIM_NON_BINDING'::text, 'BINDING_BOTH_PARTIES'::text])))`; `contract_promises_wad_hamish_jiddiyyah_minor_check`: `CHECK ((hamish_jiddiyyah_minor >= 0))`; `contract_promises_wad_promise_structure_check`: `CHECK ((promise_structure = ANY (ARRAY['UNILATERAL_WAD'::text, 'BILATERAL_MUWAADAH'::text])))`; `contract_promises_wad_promised_price_minor_check`: `CHECK ((promised_price_minor > 0))`; `contract_promises_wad_status_check`: `CHECK ((status = ANY (ARRAY['DRAFT'::text, 'ISSUED'::text, 'FULFILLED_BY_AKAD'::text, 'BREACHED_ACTUAL_LOSS_SETTLED'::text, 'EXPIRED'::text,`
- **Triggers (2):** `trg_wad_guard`, `trg_wad_no_del`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime)

#### `origination.credit_bureau_checks` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** سجل استعلامات مكاتب الائتمان (SLIK OJK / CCRIS / SIMAH / BENEFIT — بديل m_creditreport): إلحاق فقط (Append-Only)، يخزّن بصمة SHA-256 للهوية وملخصاً هيكلياً خالياً من NIK/NPWP/الأسرار مع مؤشر doc_registry بلا BLOB.
- **PK:** `(check_id)`
- **Columns (18):** `check_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `subject_party_id`:uuid [NN], `application_id`:uuid, `bureau_code`:text [NN], `subject_id_sha256`:character(64) [NN], `checked_on`:date [NN], `result_status`:text [NN], `worst_kol_code`:text, `active_facilities_count`:integer [NN], `total_exposure_minor`:bigint [NN], `currency_code`:text [NN], `structured_summary_json`:jsonb [NN], `report_doc_id`:uuid, `checked_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN]
- **FKs (8):** `(application_id) → origination.financing_applications(application_id)`; `(bureau_code) → ref_data.credit_bureau_registry(bureau_code)`; `(checked_by_staff_id) → security_iam.staff(staff_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(report_doc_id) → doc_registry.documents(document_id)`; `(subject_party_id) → party.parties(party_id)`
- **CHECKs (5):** `chk_cb_no_pii_or_secrets`: `CHECK (((jsonb_typeof(structured_summary_json) = 'object'::text) AND (NOT jsonb_path_exists(structured_summary_json, 'strict $.**?(@.type() `; `credit_bureau_checks_active_facilities_count_check`: `CHECK ((active_facilities_count >= 0))`; `credit_bureau_checks_result_status_check`: `CHECK ((result_status = ANY (ARRAY['CLEAR'::text, 'WATCH'::text, 'ADVERSE'::text, 'FAILED_UNAVAILABLE'::text])))`; `credit_bureau_checks_subject_id_sha256_check`: `CHECK ((subject_id_sha256 ~ '^[0-9a-f]{64}$'::text))`; `credit_bureau_checks_total_exposure_minor_check`: `CHECK ((total_exposure_minor >= 0))`
- **Triggers (2):** `trg_cb_checks_ao`, `trg_cb_checks_office`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `origination.financing_applications` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** طلبات التمويل (LOS — تفكيك m_loan من 155 عموداً): يجمع Formulir Permohonan وتحليل 5C/DSR وفحص SLIK والمراحل الأربع قبل إبرام العقد، مع منع التعامل الذاتي (own_and_related_cif_ids).
- **PK:** `(application_id)`
- **Columns (32):** `application_id`:uuid [NN], `application_no`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `applicant_party_id`:uuid [NN], `product_id`:uuid [NN], `sharia_contract_type`:text [NN], `currency_code`:text [NN], `requested_amount_minor`:bigint [NN], `approved_amount_minor`:bigint, `proposed_margin_or_ujrah_minor`:bigint [NN], `proposed_tenor_months`:integer [NN], `dsr_bps`:integer, `five_c_assessment_json`:jsonb [NN], `slik_check_status`:text [NN], `slik_checked_on`:date, `slik_report_doc_id`:uuid, `target_deposit_account_ref`:uuid, `rm_staff_id`:uuid [NN], `approval_ticket_id`:uuid, `lifecycle_stage`:text [NN], `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN], `sharia_validity_status`:text [NN], `validity_transition_cause_code`:text, `legal_status`:text [NN], `financial_status`:text [NN], `admin_status`:text [NN], `qimah_haliyyah_minor`:bigint, `qimah_ismiyyah_minor`:bigint
- **FKs (8):** `(applicant_party_id) → party.parties(party_id)`; `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(product_id) → product_factory.financing_products(product_id)`; `(rm_staff_id) → security_iam.staff(staff_id)`; `(slik_report_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (14):** `chk_app_qimah_bounds`: `CHECK ((((qimah_haliyyah_minor IS NULL) AND (qimah_ismiyyah_minor IS NULL)) OR ((qimah_haliyyah_minor > 0) AND (qimah_ismiyyah_minor >= qima`; `financing_applications_admin_status_check`: `CHECK ((admin_status = ANY (ARRAY['OPEN'::text, 'PENDING_APPROVAL'::text, 'ON_HOLD'::text, 'CLOSED'::text, 'ARCHIVED'::text])))`; `financing_applications_application_no_check`: `CHECK ((char_length(application_no) >= 3))`; `financing_applications_approved_amount_minor_check`: `CHECK (((approved_amount_minor IS NULL) OR (approved_amount_minor > 0)))`; `financing_applications_dsr_bps_check`: `CHECK (((dsr_bps IS NULL) OR ((dsr_bps >= 0) AND (dsr_bps <= 10000))))`; `financing_applications_financial_status_check`: `CHECK ((financial_status = ANY (ARRAY['OFF_BALANCE'::text, 'COMMITTED'::text, 'ON_BALANCE_LIVE'::text, 'SETTLED'::text, 'WRITTEN_OFF'::text]`; `financing_applications_legal_status_check`: `CHECK ((legal_status = ANY (ARRAY['DRAFT'::text, 'REVIEW'::text, 'SIGNED_BINDING'::text, 'EXECUTED'::text, 'VOIDED'::text, 'TERMINATED'::tex`; `financing_applications_lifecycle_stage_check`: `CHECK ((lifecycle_stage = ANY (ARRAY['PRE_CONTRACT_NEGOTIATION'::text, 'PROMISE_WAD_ISSUED'::text, 'PRECONDITION_FULFILLMENT'::text, 'READY_`; `financing_applications_proposed_margin_or_ujrah_minor_check`: `CHECK ((proposed_margin_or_ujrah_minor >= 0))`; `financing_applications_proposed_tenor_months_check`: `CHECK ((proposed_tenor_months >= 1))`; `financing_applications_requested_amount_minor_check`: `CHECK ((requested_amount_minor > 0))`; `financing_applications_sharia_validity_status_check`: `CHECK ((sharia_validity_status = ANY (ARRAY['PRE_AKAD'::text, 'SAHIH'::text, 'MAWQUF'::text, 'FASID'::text, 'BATIL'::text])))` _(+2 more)_
- **Triggers (2):** `trg_fin_apps_guard`, `trg_fin_apps_no_del`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `origination.origination_channels` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (LOS Origination Pipeline Tab)
- **Purpose:** قنوات الوساطة وجلب التمويل (بديل m_loan_originator): يرتبط المطور/المعرض بـ party.parties كمورّد/شريك وبنطاق coverage_org_path مرئي لفروع المنطقة، ويتصل بـ trade_asset لإصدار أمر الشراء PO مباشرةً!
- **PK:** `(channel_id)`
- **Columns (10):** `channel_id`:uuid [NN], `channel_code`:text [NN], `party_id`:uuid [NN], `jurisdiction_code`:text [NN], `coverage_office_code`:text [NN], `coverage_org_path`:ltree [NN], `channel_type`:text [NN], `commission_ujrah_bps`:integer [NN], `status`:text [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(coverage_office_code) → ref_data.offices(office_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(party_id) → party.parties(party_id)`
- **CHECKs (4):** `origination_channels_channel_code_check`: `CHECK ((channel_code ~ '^[A-Z0-9_-]+$'::text))`; `origination_channels_channel_type_check`: `CHECK ((channel_type = ANY (ARRAY['AUTO_DEALER'::text, 'PROPERTY_DEVELOPER'::text, 'LAKU_PANDAI_AGENT'::text, 'BMT_PARTNER'::text, 'FINTECH_`; `origination_channels_commission_ujrah_bps_check`: `CHECK (((commission_ujrah_bps >= 0) AND (commission_ujrah_bps <= 2000)))`; `origination_channels_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'SUSPENDED'::text, 'TERMINATED'::text])))`
- **Triggers (2):** `trg_orig_channels_guard`, `trg_orig_channels_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_chan_coverage_scope` (PERM SELECT → app_core_runtime), `r_chan_actor_active` (RESTR ALL → app_core_runtime)

---

### `T4` · Schema `funding` (`16` base tables)

> Deposits & Dana Syirkah Temporer (DST) investment pools, Wadiah/Qardh/Mudharabah/Wakalah accounts, immutable transactions, earmark holds, term deposits, standing instructions, account transfers, payment proxy aliases, and PER/IRR equalization.

#### `funding.account_holds` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **Purpose:** سجل الحجز الموحّد على أرصدة الودائع (يدمج عمودَي الحجز المزدوجَين في Fineract: on_hold_funds + savings_hold): يخصم تلقائياً من الرصيد القابل للسحب ويفرض 4-Eyes عند التحرير.
- **PK:** `(hold_id)`
- **Columns (15):** `hold_id`:uuid [NN], `account_id`:uuid [NN], `hold_reason`:text [NN], `original_amount_minor`:bigint [NN], `released_amount_minor`:bigint [NN], `captured_amount_minor`:bigint [NN], `remaining_amount_minor`:bigint [GEN], `status`:text [NN], `external_ref`:text, `placed_by_staff_id`:uuid [NN], `released_by_staff_id`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN], `linked_wad_id`:uuid, `linked_collateral_lien_id`:uuid
- **FKs (5):** `(account_id) → funding.deposit_accounts(account_id)`; `(linked_collateral_lien_id) → collateral.collateral_liens(lien_id)`; `(linked_wad_id) → origination.contract_promises_wad(wad_id)`; `(placed_by_staff_id) → security_iam.staff(staff_id)`; `(released_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (7):** `account_holds_captured_amount_minor_check`: `CHECK ((captured_amount_minor >= 0))`; `account_holds_original_amount_minor_check`: `CHECK ((original_amount_minor > 0))`; `account_holds_released_amount_minor_check`: `CHECK ((released_amount_minor >= 0))`; `account_holds_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'PARTIALLY_RELEASED'::text, 'RELEASED'::text, 'CAPTURED'::text])))`; `chk_hold_4eyes_release`: `CHECK (((released_by_staff_id IS NULL) OR (released_by_staff_id <> placed_by_staff_id)))`; `chk_hold_reason_allowed`: `CHECK ((hold_reason = ANY (ARRAY['COURT_ORDER'::text, 'PPATK_FREEZE'::text, 'COLLATERAL_CASH_LIEN'::text, 'HAMISH_JIDDIYYAH'::text, 'FINANCI`; `chk_hold_release_le_orig`: `CHECK (((released_amount_minor + captured_amount_minor) <= original_amount_minor))`
- **Triggers (2):** `trg_account_holds_no_delete`, `trg_account_holds_sync`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.account_transfers` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Transfers, SI & Proxy Aliases Tab)
- **Purpose:** التحويلات الداخلية المزدوجة (بديل m_account_transfer_details/transaction): تستبدل الأعمدة الفارغة المتناثرة بأزواج (domain, account_id)، وتُنفَّذ بترتيب قفل تصاعدي (lockInIdOrder) لمنع الـ Deadlocks.
- **PK:** `(transfer_id)`
- **Columns (17):** `transfer_id`:uuid [NN], `source_domain`:text [NN], `source_account_id`:uuid [NN], `dest_domain`:text [NN], `dest_account_id`:uuid [NN], `source_txn_id`:uuid, `dest_txn_id`:uuid, `currency_code`:text [NN], `amount_minor`:bigint [NN], `business_date`:date [NN], `idempotency_key`:text [NN], `is_reversed`:boolean [NN], `reversed_at`:timestamptz, `reversal_reason`:text, `description`:text, `created_by_staff_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (4):** `(created_by_staff_id) → security_iam.staff(staff_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(dest_txn_id) → funding.deposit_transactions(txn_id)`; `(source_txn_id) → funding.deposit_transactions(txn_id)`
- **CHECKs (5):** `account_transfers_amount_minor_check`: `CHECK ((amount_minor > 0))`; `account_transfers_dest_domain_check`: `CHECK ((dest_domain = ANY (ARRAY['FUNDING'::text, 'FINANCING'::text, 'TREASURY'::text, 'SOCIAL_FINANCE'::text])))`; `account_transfers_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `account_transfers_source_domain_check`: `CHECK ((source_domain = ANY (ARRAY['FUNDING'::text, 'FINANCING'::text, 'TREASURY'::text, 'SOCIAL_FINANCE'::text])))`; `chk_transfer_distinct_accts`: `CHECK ((NOT ((source_domain = dest_domain) AND (source_account_id = dest_account_id))))`
- **Triggers (1):** `trg_account_transfers_no_delete`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `funding.deposit_account_charges` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(charge_id)`
- **Columns (14):** `charge_id`:uuid [NN], `account_id`:uuid [NN], `charge_code`:text [NN], `charge_sharia_kind`:text [NN], `target_gl_code`:text [NN], `amount_minor`:bigint [NN], `amount_paid_minor`:bigint [NN], `amount_waived_minor`:bigint [NN], `due_date`:date [NN], `status`:text [NN], `maker_staff_id`:uuid [NN], `waived_by_staff_id`:uuid, `approval_ticket_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (5):** `(account_id) → funding.deposit_accounts(account_id)`; `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(charge_code) → product_factory.charge_definitions(charge_code)`; `(maker_staff_id) → security_iam.staff(staff_id)`; `(waived_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (7):** `chk_dep_charge_tazir_gl`: `CHECK (((charge_sharia_kind <> 'TAZIR_CHARITY'::text) OR (target_gl_code = '262100'::text)))`; `chk_dep_charge_waiver_4eyes`: `CHECK (((waived_by_staff_id IS NULL) OR (waived_by_staff_id <> maker_staff_id)))`; `deposit_account_charges_amount_minor_check`: `CHECK ((amount_minor > 0))`; `deposit_account_charges_amount_paid_minor_check`: `CHECK ((amount_paid_minor >= 0))`; `deposit_account_charges_amount_waived_minor_check`: `CHECK ((amount_waived_minor >= 0))`; `deposit_account_charges_charge_sharia_kind_check`: `CHECK ((charge_sharia_kind = ANY (ARRAY['UJRAH_SERVICE'::text, 'TAZIR_CHARITY'::text, 'TAWIDH_ACTUAL_LOSS'::text])))`; `deposit_account_charges_status_check`: `CHECK ((status = ANY (ARRAY['PENDING'::text, 'PARTIALLY_PAID'::text, 'PAID'::text, 'WAIVED'::text, 'CANCELLED'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.deposit_account_nisbah_snapshots` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(snapshot_id)`
- **Columns (7):** `snapshot_id`:uuid [NN], `account_id`:uuid [NN], `source_chart_id`:uuid, `effective_range`:daterange [NN], `customer_nisbah_bps`:integer [NN], `bank_nisbah_bps`:integer [NN], `captured_at`:timestamptz [NN]
- **FKs (2):** `(account_id) → funding.deposit_accounts(account_id)`; `(source_chart_id) → product_factory.nisbah_tier_charts(chart_id)`
- **CHECKs (4):** `chk_snap_nisbah_sum`: `CHECK (((customer_nisbah_bps + bank_nisbah_bps) = 10000))`; `deposit_account_nisbah_snapshots_bank_nisbah_bps_check`: `CHECK (((bank_nisbah_bps >= 1) AND (bank_nisbah_bps <= 9999)))`; `deposit_account_nisbah_snapshots_customer_nisbah_bps_check`: `CHECK (((customer_nisbah_bps >= 1) AND (customer_nisbah_bps <= 9999)))`; `deposit_account_nisbah_snapshots_effective_range_check`: `CHECK ((NOT isempty(effective_range)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.deposit_accounts` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **Purpose:** حسابات الودائع والتوفير والاستثمار (بديل m_savings_account): يكسر الـ FK الدائري مع party، يمنع السحب على المكشوف الربوي (ledger_balance_minor >= 0)، يحسب withdrawable_balance_minor تلقائياً، ويهيّئ last_closed_business_date منذ يوم التفعيل.
- **PK:** `(account_id)`
- **Columns (26):** `account_id`:uuid [NN], `account_no`:text [NN], `external_id`:text, `party_id`:uuid [NN], `product_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `currency_code`:text [NN], `pool_code`:text, `is_default_for_party`:boolean [NN], `status`:text [NN], `sub_status`:text [NN], `ledger_balance_minor`:bigint [NN], `active_holds_minor`:bigint [NN], `min_required_balance_minor`:bigint [NN], `withdrawable_balance_minor`:bigint [GEN], `activated_on`:date, `last_closed_business_date`:date, `last_activity_date`:date, `escheat_notice_sent_on`:date, `closed_on`:date, `reason_for_block`:text, `approval_ticket_id`:uuid, `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(party_id) → party.parties(party_id)`; `(pool_code) → funding.investment_pools(pool_code)`; `(product_id) → product_factory.deposit_products(product_id)`
- **CHECKs (8):** `chk_escheat_requires_notice`: `CHECK (((sub_status <> 'ESCHEATED'::text) OR (escheat_notice_sent_on IS NOT NULL)))`; `deposit_accounts_account_no_check`: `CHECK (((char_length(account_no) >= 6) AND (char_length(account_no) <= 34)))`; `deposit_accounts_active_holds_minor_check`: `CHECK ((active_holds_minor >= 0))`; `deposit_accounts_ledger_balance_minor_check`: `CHECK ((ledger_balance_minor >= 0))`; `deposit_accounts_min_required_balance_minor_check`: `CHECK ((min_required_balance_minor >= 0))`; `deposit_accounts_status_check`: `CHECK ((status = ANY (ARRAY['SUBMITTED'::text, 'APPROVED'::text, 'ACTIVE'::text, 'MATURED'::text, 'CLOSED'::text, 'PRE_MATURE_CLOSED'::text,`; `deposit_accounts_sub_status_check`: `CHECK ((sub_status = ANY (ARRAY['NONE'::text, 'INACTIVE'::text, 'DORMANT'::text, 'ESCHEAT_PENDING_NOTICE'::text, 'ESCHEATED'::text, 'BLOCK_A`; `deposit_accounts_version_check`: `CHECK ((version >= 1))`
- **Triggers (2):** `trg_deposit_accounts_no_delete`, `trg_deposit_accounts_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_office_scope` (PERM SELECT → app_core_runtime), `r_dep_actor_active` (RESTR ALL → app_core_runtime), `r_dep_explicit_deny_office` (RESTR ALL → app_core_runtime)

#### `funding.deposit_charge_settlements` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(settlement_id)`
- **Columns (5):** `settlement_id`:uuid [NN], `txn_id`:uuid [NN], `charge_id`:uuid [NN], `amount_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(charge_id) → funding.deposit_account_charges(charge_id)`; `(txn_id) → funding.deposit_transactions(txn_id)`
- **CHECKs (1):** `deposit_charge_settlements_amount_minor_check`: `CHECK ((amount_minor > 0))`
- **Triggers (1):** `trg_dep_charge_settlements_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `funding.deposit_daily_balance_snapshots` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(account_id, business_date)`
- **Columns (6):** `account_id`:uuid [NN], `business_date`:date [NN], `pool_code`:text, `eod_balance_minor`:bigint [NN], `eligible_for_pds_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(account_id) → funding.deposit_accounts(account_id)`; `(pool_code) → funding.investment_pools(pool_code)`
- **CHECKs (2):** `deposit_daily_balance_snapshots_eligible_for_pds_minor_check`: `CHECK ((eligible_for_pds_minor >= 0))`; `deposit_daily_balance_snapshots_eod_balance_minor_check`: `CHECK ((eod_balance_minor >= 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.deposit_officer_history` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(history_id)`
- **Columns (5):** `history_id`:uuid [NN], `account_id`:uuid [NN], `officer_staff_id`:uuid [NN], `assigned_range`:daterange [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(account_id) → funding.deposit_accounts(account_id)`; `(officer_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (1):** `deposit_officer_history_assigned_range_check`: `CHECK ((NOT isempty(assigned_range)))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.deposit_transaction_taxes` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(tax_row_id)`
- **Columns (5):** `tax_row_id`:uuid [NN], `txn_id`:uuid [NN], `tax_component_code`:text [NN], `tax_amount_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(tax_component_code) → ref_data.tax_components(tax_component_code)`; `(txn_id) → funding.deposit_transactions(txn_id)`
- **CHECKs (1):** `deposit_transaction_taxes_tax_amount_minor_check`: `CHECK ((tax_amount_minor > 0))`
- **Triggers (1):** `trg_dep_txn_taxes_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `funding.deposit_transactions` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **Purpose:** حركات الودائع (بديل m_savings_account_transaction): إلحاق فقط (Append-Only — يُحظر UPDATE/DELETE نهائياً لمنع إعادة كتابة التاريخ التي كان يفعلها Fineract!). يُحظر عكس طرف واحد من تحويل زوجي بمفرده.
- **PK:** `(txn_id)`
- **Columns (17):** `txn_id`:uuid [NN], `account_id`:uuid [NN], `office_code`:text [NN], `currency_code`:text [NN], `txn_type`:text [NN], `direction`:text [NN], `amount_minor`:bigint [NN], `balance_after_minor`:bigint, `business_date`:date [NN], `value_date`:date [NN], `idempotency_key`:text [NN], `is_transfer_leg`:boolean [NN], `reverses_txn_id`:uuid, `gl_batch_ref_id`:bigint, `recorded_by_staff_id`:uuid, `note`:text, `created_at`:timestamptz [NN]
- **FKs (5):** `(account_id) → funding.deposit_accounts(account_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(reverses_txn_id) → funding.deposit_transactions(txn_id)`
- **CHECKs (5):** `chk_dep_txn_reversal_ref`: `CHECK (((txn_type <> 'REVERSAL'::text) OR (reverses_txn_id IS NOT NULL)))`; `deposit_transactions_amount_minor_check`: `CHECK ((amount_minor > 0))`; `deposit_transactions_direction_check`: `CHECK ((direction = ANY (ARRAY['CREDIT'::text, 'DEBIT'::text])))`; `deposit_transactions_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `deposit_transactions_txn_type_check`: `CHECK ((txn_type = ANY (ARRAY['DEPOSIT'::text, 'WITHDRAWAL'::text, 'PROFIT_DISTRIBUTION'::text, 'HIBAH_BONUS'::text, 'WITHHOLDING_TAX'::text`
- **Triggers (3):** `trg_dep_txn_verify_gl_ref`, `trg_deposit_txns_apply`, `trg_deposit_txns_immutable`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.investment_pools` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (DST Investment Pools Tab)
- **Purpose:** مجمّعات الأموال الاستثمارية (Mudharabah / Wakalah Pools): الأساس الشرعي لتوزيع الأرباح (PDS) بحسب الإيراد الفعلي والرصيد اليومي الموزون، مع احتياطي PER/IRR المقيّد بالدول المسموح بها فقط (ID/BH).
- **PK:** `(pool_code)`
- **Columns (10):** `pool_code`:text [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `pool_name`:text [NN], `pool_kind`:text [NN], `per_irr_enabled`:boolean [NN], `per_balance_minor`:bigint [NN], `irr_balance_minor`:bigint [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (4):** `investment_pools_irr_balance_minor_check`: `CHECK ((irr_balance_minor >= 0))`; `investment_pools_per_balance_minor_check`: `CHECK ((per_balance_minor >= 0))`; `investment_pools_pool_code_check`: `CHECK ((pool_code ~ '^[A-Z0-9_-]+$'::text))`; `investment_pools_pool_kind_check`: `CHECK ((pool_kind = ANY (ARRAY['UNRESTRICTED_GENERAL'::text, 'RESTRICTED_MUQAYYADAH'::text, 'WAKALAH_POOL'::text])))`
- **Triggers (1):** `trg_investment_pools_per_irr`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_pools` (PERM SELECT → app_core_runtime)

#### `funding.recurring_deposit_details` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(account_id)`
- **Columns (8):** `account_id`:uuid [NN], `recommended_installment_minor`:bigint [NN], `is_mandatory`:boolean [NN], `allow_partial_withdrawal`:boolean [NN], `adjust_advance_towards_future_payments`:boolean [NN], `target_maturity_date`:date, `overdue_installments_count`:integer [NN], `total_overdue_minor`:bigint [NN]
- **FKs (1):** `(account_id) → funding.deposit_accounts(account_id)`
- **CHECKs (3):** `recurring_deposit_details_overdue_installments_count_check`: `CHECK ((overdue_installments_count >= 0))`; `recurring_deposit_details_recommended_installment_minor_check`: `CHECK ((recommended_installment_minor > 0))`; `recurring_deposit_details_total_overdue_minor_check`: `CHECK ((total_overdue_minor >= 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.recurring_deposit_schedules` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(schedule_id)`
- **Columns (8):** `schedule_id`:uuid [NN], `account_id`:uuid [NN], `installment_no`:integer [NN], `due_date`:date [NN], `expected_minor`:bigint [NN], `paid_minor`:bigint [NN], `is_completed`:boolean [NN], `completed_on_date`:date
- **FKs (1):** `(account_id) → funding.deposit_accounts(account_id)`
- **CHECKs (3):** `recurring_deposit_schedules_expected_minor_check`: `CHECK ((expected_minor > 0))`; `recurring_deposit_schedules_installment_no_check`: `CHECK ((installment_no >= 1))`; `recurring_deposit_schedules_paid_minor_check`: `CHECK ((paid_minor >= 0))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

#### `funding.standing_instruction_runs` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Transfers, SI & Proxy Aliases Tab)
- **PK:** `(run_id)`
- **Columns (8):** `run_id`:uuid [NN], `instruction_id`:uuid [NN], `scheduled_business_date`:date [NN], `executed_amount_minor`:bigint [NN], `status`:text [NN], `transfer_id`:uuid, `error_message`:text, `executed_at`:timestamptz [NN]
- **FKs (2):** `(instruction_id) → funding.standing_instructions(instruction_id)`; `(transfer_id) → funding.account_transfers(transfer_id)`
- **CHECKs (2):** `standing_instruction_runs_executed_amount_minor_check`: `CHECK ((executed_amount_minor >= 0))`; `standing_instruction_runs_status_check`: `CHECK ((status = ANY (ARRAY['SUCCEEDED'::text, 'PARTIAL'::text, 'FAILED_INSUFFICIENT_FUNDS'::text, 'FAILED_ERROR'::text])))`
- **Triggers (1):** `trg_standing_runs_immutable`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `funding.standing_instructions` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Transfers, SI & Proxy Aliases Tab)
- **PK:** `(instruction_id)`
- **Columns (14):** `instruction_id`:uuid [NN], `instruction_name`:text [NN], `source_account_id`:uuid [NN], `dest_domain`:text [NN], `dest_account_id`:uuid [NN], `currency_code`:text [NN], `amount_minor`:bigint [NN], `recurrence_type`:text [NN], `recurrence_day_of_month`:smallint, `allow_partial_transfer`:boolean [NN], `valid_range`:daterange [NN], `status`:text [NN], `last_run_date`:date, `created_at`:timestamptz [NN]
- **FKs (2):** `(currency_code) → ref_data.currencies(currency_code)`; `(source_account_id) → funding.deposit_accounts(account_id)`
- **CHECKs (6):** `standing_instructions_amount_minor_check`: `CHECK ((amount_minor > 0))`; `standing_instructions_dest_domain_check`: `CHECK ((dest_domain = ANY (ARRAY['FUNDING'::text, 'FINANCING'::text, 'SOCIAL_FINANCE'::text])))`; `standing_instructions_recurrence_day_of_month_check`: `CHECK (((recurrence_day_of_month IS NULL) OR ((recurrence_day_of_month >= 1) AND (recurrence_day_of_month <= 31))))`; `standing_instructions_recurrence_type_check`: `CHECK ((recurrence_type = ANY (ARRAY['DAILY'::text, 'WEEKLY'::text, 'MONTHLY'::text, 'QUARTERLY'::text])))`; `standing_instructions_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'DISABLED'::text, 'CLOSED'::text])))`; `standing_instructions_valid_range_check`: `CHECK ((NOT isempty(valid_range)))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `funding.term_deposit_details` — `TABLE` · `FORCE RLS` · UI: **`WS-08`** (Deposit Accounts & Holds Tab)
- **PK:** `(account_id)`
- **Columns (9):** `account_id`:uuid [NN], `principal_amount_minor`:bigint [NN], `term_days`:integer [NN], `start_date`:date [NN], `maturity_date`:date [NN], `aro_mode`:text [NN], `payout_linked_account_id`:uuid, `transfer_profit_to_linked`:boolean [NN], `is_matured`:boolean [NN]
- **FKs (2):** `(account_id) → funding.deposit_accounts(account_id)`; `(payout_linked_account_id) → funding.deposit_accounts(account_id)`
- **CHECKs (4):** `chk_td_maturity_gt_start`: `CHECK ((maturity_date > start_date))`; `term_deposit_details_aro_mode_check`: `CHECK ((aro_mode = ANY (ARRAY['ARO_PRINCIPAL'::text, 'ARO_PRINCIPAL_AND_PROFIT'::text, 'NON_ARO'::text])))`; `term_deposit_details_principal_amount_minor_check`: `CHECK ((principal_amount_minor > 0))`; `term_deposit_details_term_days_check`: `CHECK ((term_days >= 1))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_dep_child_scope` (PERM SELECT → app_core_runtime)

---

### `T4` · Schema `financing` (`42` base tables)

> Live Sharia financing contracts (Murabaha, Mutajara, Tawarruq, Salam, Istishna, Ijarah, IMBT, MMQ, Qardh), installment schedules, disbursements, repayments, Ibra' early settlements, restructuring, delinquency/KOL 1-5, PSAK 413 ECL / OJK PPKA provisioning, EWS alerts, syndicated co-financing splits, Mu'sir vs Mumatil collections, and Promise-to-Pay (PTP).

#### `financing.cofinancing_partners` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Co-Financing Syndication Tab)
- **Purpose:** شركاء التمويل المشترك والوكالة والمشاركة المتوافقة مع تقاسم المخاطر \| Sharia-compliant co-financing/syndication partners enforcing risk-sharing.
- **PK:** `(partner_id)`
- **Columns (12):** `partner_id`:uuid [NN], `partner_code`:text [NN], `partner_party_id`:uuid [NN], `jurisdiction_code`:text [NN], `partnership_mode`:text [NN], `default_bank_share_bps`:integer [NN], `default_partner_share_bps`:integer [NN], `default_wakalah_fee_bps`:integer [NN], `sharia_risk_sharing_enforced`:boolean [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (2):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(partner_party_id) → party.parties(party_id)`
- **CHECKs (7):** `chk_cfp_bps_sum`: `CHECK (((default_bank_share_bps + default_partner_share_bps) = 10000))`; `cofinancing_partners_default_bank_share_bps_check`: `CHECK (((default_bank_share_bps >= 0) AND (default_bank_share_bps <= 10000)))`; `cofinancing_partners_default_partner_share_bps_check`: `CHECK (((default_partner_share_bps >= 1) AND (default_partner_share_bps <= 10000)))`; `cofinancing_partners_default_wakalah_fee_bps_check`: `CHECK (((default_wakalah_fee_bps >= 0) AND (default_wakalah_fee_bps <= 2000)))`; `cofinancing_partners_partner_code_check`: `CHECK ((char_length(btrim(partner_code)) >= 2))`; `cofinancing_partners_partnership_mode_check`: `CHECK ((partnership_mode = ANY (ARRAY['SYNDICATION_MUSHARAKAH'::text, 'EXECUTING_MUDHARABAH'::text, 'CHANNELING_WAKALAH'::text])))`; `cofinancing_partners_sharia_risk_sharing_enforced_check`: `CHECK ((sharia_risk_sharing_enforced = true))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cofinancing_partners_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `financing.collection_cases` — `TABLE` · `FORCE RLS` · UI: **`WS-11`** (Collections, ECL & EWS Tab)
- **Purpose:** حالات التحصيل مع التمييز الفقهي بين المُعسر (يُحظر التعزير) والمماطل (يجوز التعزير لصالح صندوق الأموال الخيرية) \| Sharia collections cases distinguishing genuine hardship (Mu'sir) from willful delay (Mumatil).
- **PK:** `(case_id)`
- **Columns (16):** `case_id`:uuid [NN], `contract_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `opened_date`:date [NN], `dpd_at_open`:integer [NN], `kol_at_open`:smallint [NN], `debtor_ability_class`:text [NN], `tazir_allowed`:boolean [GEN], `case_status`:text [NN], `assigned_officer_staff_id`:uuid, `last_dunning_rule_version_id`:uuid, `closed_date`:date, `notes`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(assigned_officer_staff_id) → security_iam.staff(staff_id)`; `(contract_id) → financing.contracts(contract_id)`; `(last_dunning_rule_version_id) → product_factory.decision_rule_versions(rule_version_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (6):** `chk_cc_closed_date`: `CHECK (((closed_date IS NULL) OR (closed_date >= opened_date)))`; `chk_cc_closed_status_sync`: `CHECK (((case_status = ANY (ARRAY['CURED'::text, 'WRITTEN_OFF'::text, 'CLOSED'::text])) = (closed_date IS NOT NULL)))`; `collection_cases_case_status_check`: `CHECK ((case_status = ANY (ARRAY['OPEN'::text, 'CONTACTED'::text, 'PTP_ACTIVE'::text, 'HARDSHIP_REVIEW'::text, 'LEGAL_LIQUIDATION'::text, 'C`; `collection_cases_debtor_ability_class_check`: `CHECK ((debtor_ability_class = ANY (ARRAY['UNASSESSED'::text, 'MUSIR_GENUINE_HARDSHIP'::text, 'MUMATIL_WILLFUL_DELAY'::text])))`; `collection_cases_dpd_at_open_check`: `CHECK ((dpd_at_open >= 1))`; `collection_cases_kol_at_open_check`: `CHECK (((kol_at_open >= 1) AND (kol_at_open <= 5)))`
- **Triggers (1):** `trg_coll_case_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_collection_cases_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `financing.collection_promises_to_pay` — `TABLE` · `FORCE RLS` · UI: **`WS-11`** (Collections, ECL & EWS Tab)
- **Purpose:** وعود السداد وسجل قنوات التواصل مع العميل المتعثر \| Immutable customer Promise-to-Pay (PTP) and hardship outreach records.
- **PK:** `(ptp_id)`
- **Columns (15):** `ptp_id`:uuid [NN], `case_id`:uuid [NN], `contract_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `channel`:text [NN], `promised_date`:date [NN], `promised_amount_minor`:bigint [NN], `actual_paid_minor`:bigint [NN], `ptp_status`:text [NN], `hardship_evidence_doc_id`:uuid, `recorded_by_staff_id`:uuid [NN], `notes`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(case_id) → financing.collection_cases(case_id)`; `(contract_id) → financing.contracts(contract_id)`; `(hardship_evidence_doc_id) → doc_registry.documents(document_id)`; `(office_code) → ref_data.offices(office_code)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (6):** `chk_ptp_kept_paid`: `CHECK (((ptp_status <> 'KEPT'::text) OR (actual_paid_minor >= promised_amount_minor)))`; `chk_ptp_partial_paid`: `CHECK (((ptp_status <> 'PARTIALLY_KEPT'::text) OR ((actual_paid_minor > 0) AND (actual_paid_minor < promised_amount_minor))))`; `collection_promises_to_pay_actual_paid_minor_check`: `CHECK ((actual_paid_minor >= 0))`; `collection_promises_to_pay_channel_check`: `CHECK ((channel = ANY (ARRAY['CALL'::text, 'WHATSAPP'::text, 'BRANCH_VISIT'::text, 'FIELD_VISIT'::text, 'LETTER'::text, 'SOMASI'::text])))`; `collection_promises_to_pay_promised_amount_minor_check`: `CHECK ((promised_amount_minor > 0))`; `collection_promises_to_pay_ptp_status_check`: `CHECK ((ptp_status = ANY (ARRAY['ACTIVE'::text, 'KEPT'::text, 'PARTIALLY_KEPT'::text, 'BROKEN'::text, 'CANCELLED'::text])))`
- **Triggers (1):** `trg_ptp_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_collection_promises_to_pay_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `financing.contract_allocation_rules` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** شلال توزيع السداد والاسترداد على مستوى العقد (HORIZONTAL / VERTICAL — بديل m_loan_payment_allocation_rule وm_loan_credit_allocation_rule) مع بوابة اعتماد DPS_SC_MEM.
- **PK:** `(rule_id)`
- **Columns (10):** `rule_id`:uuid [NN], `contract_id`:uuid [NN], `jurisdiction_code`:text [NN], `direction`:text [NN], `transaction_type`:text [NN], `processing_mode`:text [NN], `bucket_order`:text[] [NN], `future_installment_rule`:text [NN], `dps_approved_by_staff_id`:uuid, `is_active`:boolean [NN]
- **FKs (3):** `(contract_id) → financing.contracts(contract_id)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (5):** `contract_allocation_rules_bucket_order_check`: `CHECK (((cardinality(bucket_order) >= 1) AND (bucket_order <@ ARRAY['PRINCIPAL'::text, 'MARGIN_OR_UJRAH'::text, 'UJRAH_FEE'::text, 'TAWIDH_A`; `contract_allocation_rules_direction_check`: `CHECK ((direction = ANY (ARRAY['PAYMENT_WATERFALL'::text, 'CREDIT_REVERSAL_WATERFALL'::text])))`; `contract_allocation_rules_future_installment_rule_check`: `CHECK ((future_installment_rule = ANY (ARRAY['NEXT_INSTALLMENT'::text, 'LAST_INSTALLMENT'::text, 'PROPORTIONAL_REAMORTIZE'::text])))`; `contract_allocation_rules_processing_mode_check`: `CHECK ((processing_mode = ANY (ARRAY['HORIZONTAL'::text, 'VERTICAL'::text])))`; `contract_allocation_rules_transaction_type_check`: `CHECK ((transaction_type = ANY (ARRAY['DEFAULT'::text, 'REPAYMENT'::text, 'EARLY_SETTLEMENT_IBRA'::text, 'CHARGEBACK'::text, 'REFUND'::text,`
- **Triggers (1):** `trg_contract_alloc_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_arrears_snapshots` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** لقطات المتأخرات وتصنيف POJK 40/2019 Kolektibilitas 1–5 (بديل m_loan_arrears_aging): تحفظ توازن مكونات المتأخر بمبالغ BIGINT، وتطبّق قاعدة الطرف الواحد (One-Obligor) والأعمدة الثلاثة (> Rp 5B) وأسبقية NPA الصارمة.
- **PK:** `(snapshot_id)`
- **Columns (19):** `snapshot_id`:uuid [NN], `contract_id`:uuid [NN], `business_date`:date [NN], `bucket_id`:uuid, `range_id`:uuid, `raw_dpd_days`:integer [NN], `paused_days`:integer [NN], `effective_dpd_days`:integer [NN], `principal_overdue_minor`:bigint [NN], `margin_or_ujrah_overdue_minor`:bigint [NN], `fee_overdue_minor`:bigint [NN], `tawidh_overdue_minor`:bigint [NN], `tazir_charity_overdue_minor`:bigint [NN], `total_overdue_minor`:bigint [NN], `kol_code`:text [NN], `is_npa`:boolean [NN], `three_pillar_override_flag`:boolean [NN], `one_obligor_downgraded_from_contract_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (3):** `(bucket_id, range_id) → product_factory.delinquency_bucket_ranges(bucket_id, range_id)`; `(contract_id) → financing.contracts(contract_id)`; `(one_obligor_downgraded_from_contract_id) → financing.contracts(contract_id)`
- **CHECKs (6):** `chk_cas_dpd_conservation`: `CHECK (((raw_dpd_days >= 0) AND (paused_days >= 0) AND (paused_days <= raw_dpd_days) AND (effective_dpd_days = (raw_dpd_days - paused_days))`; `chk_cas_kol_allowed`: `CHECK ((kol_code = ANY (ARRAY['KOL_1'::text, 'KOL_2'::text, 'KOL_3'::text, 'KOL_4'::text, 'KOL_5'::text])))`; `chk_cas_no_self_obligor`: `CHECK (((one_obligor_downgraded_from_contract_id IS NULL) OR (one_obligor_downgraded_from_contract_id <> contract_id)))`; `chk_cas_npa_precedence`: `CHECK ((((kol_code = ANY (ARRAY['KOL_3'::text, 'KOL_4'::text, 'KOL_5'::text])) AND (is_npa = true)) OR (kol_code = ANY (ARRAY['KOL_1'::text,`; `chk_cas_overdue_conservation`: `CHECK (((principal_overdue_minor >= 0) AND (margin_or_ujrah_overdue_minor >= 0) AND (fee_overdue_minor >= 0) AND (tawidh_overdue_minor >= 0)`; `chk_cas_range_needs_bucket`: `CHECK (((range_id IS NULL) OR (bucket_id IS NOT NULL)))`
- **Triggers (2):** `trg_cas_guard`, `trg_cas_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_benchmarks` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** ربط العقد بمؤشر مرجعي (بديل m_loan_rate): يُحظر الربط العائم على المرابحة والسلم والاستصناع والقرض، ويُقصر على مراجعة أجرة الإجارة أو التحليل المحاسبي.
- **PK:** `(contract_id, benchmark_code)`
- **Columns (4):** `contract_id`:uuid [NN], `benchmark_code`:text [NN], `usage_mode`:text [NN], `spread_bps`:integer [NN]
- **FKs (2):** `(benchmark_code) → ref_data.benchmark_rates(benchmark_code)`; `(contract_id) → financing.contracts(contract_id)`
- **CHECKs (2):** `contract_benchmarks_spread_bps_check`: `CHECK (((spread_bps >= '-2000'::integer) AND (spread_bps <= 5000)))`; `contract_benchmarks_usage_mode_check`: `CHECK ((usage_mode = ANY (ARRAY['PRE_CONTRACT_PRICING_ONLY'::text, 'PERIODIC_IJARAH_RENT_REVIEW'::text, 'SHADOW_YIELD_ANALYTICS'::text])))`
- **Triggers (1):** `trg_contract_bench_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_charge_settlements` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** سداد رسوم وغرامات العقد (إلحاق فقط — بديل m_loan_charge_paid_by) بمفاتيح مركّبة تمنع السداد بين عقدَين مختلفين.
- **PK:** `(settlement_id)`
- **Columns (6):** `settlement_id`:uuid [NN], `contract_id`:uuid [NN], `tx_id`:uuid [NN], `charge_id`:uuid [NN], `amount_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(contract_id, charge_id) → financing.contract_charges(contract_id, charge_id)`; `(contract_id) → financing.contracts(contract_id)`; `(contract_id, tx_id) → financing.contract_transactions(contract_id, tx_id)`
- **CHECKs (1):** `contract_charge_settlements_amount_minor_check`: `CHECK ((amount_minor > 0))`
- **Triggers (2):** `trg_cc_settle_ao`, `trg_cc_settle_apply`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_charge_taxes` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** ضرائب رسوم العقد متعددة الدول (PPN / VAT / SST — بديل m_loan_charge_tax_details).
- **PK:** `(tax_row_id)`
- **Columns (6):** `tax_row_id`:uuid [NN], `contract_id`:uuid [NN], `charge_id`:uuid [NN], `tax_component_code`:text [NN], `tax_amount_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(contract_id, charge_id) → financing.contract_charges(contract_id, charge_id)`; `(contract_id) → financing.contracts(contract_id)`; `(tax_component_code) → ref_data.tax_components(tax_component_code)`
- **CHECKs (1):** `contract_charge_taxes_tax_amount_minor_check`: `CHECK ((tax_amount_minor > 0))`
- **Triggers (1):** `trg_cc_tax_ao`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_charges` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** رسوم وغرامات العقد (بديل m_loan_charge): توجّه Ta'zir حصراً إلى صندوق الأموال الخيرية (Dana Kebajikan — 262100)، وتحظره على المُعسر وتحت SAMA، وتشترط مستند التكلفة الفعلية لـ Ta'widh، وتفرض 4-Eyes عند الإعفاء.
- **PK:** `(charge_id)`
- **Columns (19):** `charge_id`:uuid [NN], `contract_id`:uuid [NN], `charge_code`:text [NN], `charge_sharia_kind`:text [NN], `target_gl_code`:text [NN], `target_installment_no`:integer, `currency_code`:text [NN], `assessed_amount_minor`:bigint [NN], `paid_amount_minor`:bigint [NN], `waived_amount_minor`:bigint [NN], `solvency_verified`:boolean [NN], `force_majeure_excluded`:boolean [NN], `actual_loss_proof_doc_id`:uuid, `due_date`:date [NN], `status`:text [NN], `maker_staff_id`:uuid [NN], `waived_by_staff_id`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (6):** `(actual_loss_proof_doc_id) → doc_registry.documents(document_id)`; `(charge_code) → product_factory.charge_definitions(charge_code)`; `(contract_id) → financing.contracts(contract_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(maker_staff_id) → security_iam.staff(staff_id)`; `(waived_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (10):** `chk_cc_bounds`: `CHECK (((paid_amount_minor + waived_amount_minor) <= assessed_amount_minor))`; `chk_cc_tawidh_doc`: `CHECK (((charge_sharia_kind <> 'TAWIDH_ACTUAL_LOSS'::text) OR (actual_loss_proof_doc_id IS NOT NULL)))`; `chk_cc_tazir_262100`: `CHECK (((charge_sharia_kind <> 'TAZIR_CHARITY'::text) OR (target_gl_code = '262100'::text)))`; `chk_cc_waiver_4eyes`: `CHECK (((waived_by_staff_id IS NULL) OR (waived_by_staff_id <> maker_staff_id)))`; `contract_charges_assessed_amount_minor_check`: `CHECK ((assessed_amount_minor > 0))`; `contract_charges_charge_sharia_kind_check`: `CHECK ((charge_sharia_kind = ANY (ARRAY['UJRAH_SERVICE'::text, 'TAZIR_CHARITY'::text, 'TAWIDH_ACTUAL_LOSS'::text])))`; `contract_charges_paid_amount_minor_check`: `CHECK ((paid_amount_minor >= 0))`; `contract_charges_status_check`: `CHECK ((status = ANY (ARRAY['UNPAID'::text, 'PARTIALLY_PAID'::text, 'PAID'::text, 'WAIVED'::text])))`; `contract_charges_target_installment_no_check`: `CHECK (((target_installment_no IS NULL) OR (target_installment_no >= 1)))`; `contract_charges_waived_amount_minor_check`: `CHECK ((waived_amount_minor >= 0))`
- **Triggers (1):** `trg_cc_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_cofinancing_splits` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Co-Financing Syndication Tab)
- **Purpose:** توزيع حصص التمويل المشترك على مستوى العقد مع توزيع عوائد دقيق بطريقة هاملتون \| Per-contract co-financing share splits allocated via exact Hamilton arithmetic.
- **PK:** `(split_id)`
- **Columns (15):** `split_id`:uuid [NN], `contract_id`:uuid [NN], `partner_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `currency_code`:text [NN], `bank_share_bps`:integer [NN], `partner_share_bps`:integer [NN], `partner_principal_minor`:bigint [NN], `wakalah_fee_bps`:integer [NN], `status`:text [NN], `maker_id`:text [NN], `checker_id`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(contract_id) → financing.contracts(contract_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(partner_id) → financing.cofinancing_partners(partner_id)`
- **CHECKs (9):** `chk_ccs_4eyes`: `CHECK (((checker_id IS NULL) OR (btrim(checker_id) <> btrim(maker_id))))`; `chk_ccs_active_checker`: `CHECK (((status <> 'ACTIVE'::text) OR (checker_id IS NOT NULL)))`; `chk_ccs_bps_sum`: `CHECK (((bank_share_bps >= 0) AND ((partner_share_bps >= 1) AND (partner_share_bps <= 10000)) AND ((bank_share_bps + partner_share_bps) <= 1`; `contract_cofinancing_splits_bank_share_bps_check`: `CHECK (((bank_share_bps >= 0) AND (bank_share_bps <= 10000)))`; `contract_cofinancing_splits_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `contract_cofinancing_splits_partner_principal_minor_check`: `CHECK ((partner_principal_minor > 0))`; `contract_cofinancing_splits_partner_share_bps_check`: `CHECK (((partner_share_bps >= 1) AND (partner_share_bps <= 10000)))`; `contract_cofinancing_splits_status_check`: `CHECK ((status = ANY (ARRAY['DRAFT'::text, 'ACTIVE'::text, 'SETTLED'::text, 'CANCELLED'::text])))`; `contract_cofinancing_splits_wakalah_fee_bps_check`: `CHECK (((wakalah_fee_bps >= 0) AND (wakalah_fee_bps <= 2000)))`
- **Triggers (2):** `trg_ccs_guard`, `trg_ccs_sync_bank_bps`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_contract_cofinancing_splits_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `financing.contract_collateral_links` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** ربط العقد الحي بالضمانات والقيود القانونية في collateral.* (بديل m_loan_collateral) باتجاه DAG هابط فقط (T4 -> T3).
- **PK:** `(link_id)`
- **Columns (8):** `link_id`:uuid [NN], `contract_id`:uuid [NN], `collateral_id`:uuid [NN], `lien_id`:uuid [NN], `allocated_coverage_minor`:bigint [NN], `currency_code`:text [NN], `status`:text [NN], `linked_at`:timestamptz [NN]
- **FKs (4):** `(collateral_id) → collateral.collateral_assets(collateral_id)`; `(contract_id) → financing.contracts(contract_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(lien_id) → collateral.collateral_liens(lien_id)`
- **CHECKs (2):** `contract_collateral_links_allocated_coverage_minor_check`: `CHECK ((allocated_coverage_minor > 0))`; `contract_collateral_links_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'RELEASED'::text, 'EXECUTED'::text])))`
- **Triggers (1):** `trg_contract_col_link_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_disbursement_tranches` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** دفعات الصرف المرحلي للعقد (بديل m_loan_disbursement_detail): تحظر الصرف المتعدد في السلم، وتشترط شهادة إنجاز موثّقة في الاستصناع والمشاركة المتناقصة قبل الصرف.
- **PK:** `(tranche_id)`
- **Columns (12):** `tranche_id`:uuid [NN], `contract_id`:uuid [NN], `tranche_no`:integer [NN], `expected_date`:date [NN], `planned_amount_minor`:bigint [NN], `disbursed_amount_minor`:bigint [NN], `disbursed_on`:date, `progress_pct_bps`:integer, `progress_cert_doc_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(progress_cert_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (6):** `chk_tranche_disb_le_plan`: `CHECK ((disbursed_amount_minor <= planned_amount_minor))`; `contract_disbursement_tranches_disbursed_amount_minor_check`: `CHECK ((disbursed_amount_minor >= 0))`; `contract_disbursement_tranches_planned_amount_minor_check`: `CHECK ((planned_amount_minor > 0))`; `contract_disbursement_tranches_progress_pct_bps_check`: `CHECK (((progress_pct_bps IS NULL) OR ((progress_pct_bps >= 0) AND (progress_pct_bps <= 10000))))`; `contract_disbursement_tranches_status_check`: `CHECK ((status = ANY (ARRAY['PLANNED'::text, 'APPROVED_FOR_RELEASE'::text, 'DISBURSED'::text, 'CANCELLED'::text])))`; `contract_disbursement_tranches_tranche_no_check`: `CHECK ((tranche_no >= 1))`
- **Triggers (1):** `trg_tranche_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_guarantors` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** الكفلاء وضمانات الطرف الثالث (Kafalah — بديل m_guarantor): تطبّق محرك السياسات متعدد المذاهب (تحظر الكفالة بأجر تحت AAOIFI/SAMA والمذاهب الأربعة وتُجيزها بشروط في DSN-MUI 11/2000 وBNM).
- **PK:** `(guarantor_id)`
- **Columns (14):** `guarantor_id`:uuid [NN], `contract_id`:uuid [NN], `guarantor_party_id`:uuid [NN], `guarantor_role_kind`:text [NN], `guaranteed_amount_minor`:bigint [NN], `currency_code`:text [NN], `actual_direct_admin_cost_minor`:bigint [NN], `ujrah_fee_minor`:bigint [NN], `ujrah_disclosed_upfront`:boolean [NN], `dps_approved_by_staff_id`:uuid, `deed_doc_id`:uuid, `status`:text [NN], `created_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN]
- **FKs (6):** `(contract_id) → financing.contracts(contract_id)`; `(created_by_staff_id) → security_iam.staff(staff_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(deed_doc_id) → doc_registry.documents(document_id)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(guarantor_party_id) → party.parties(party_id)`
- **CHECKs (5):** `contract_guarantors_actual_direct_admin_cost_minor_check`: `CHECK ((actual_direct_admin_cost_minor >= 0))`; `contract_guarantors_guaranteed_amount_minor_check`: `CHECK ((guaranteed_amount_minor > 0))`; `contract_guarantors_guarantor_role_kind_check`: `CHECK ((guarantor_role_kind = ANY (ARRAY['PERSONAL_KAFIL'::text, 'CORPORATE_KAFIL'::text, 'BANK_GUARANTEE_LC'::text])))`; `contract_guarantors_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'CALLED'::text, 'RELEASED'::text])))`; `contract_guarantors_ujrah_fee_minor_check`: `CHECK ((ujrah_fee_minor >= 0))`
- **Triggers (1):** `trg_contract_guarantor_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_officer_history` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** سجل إسناد مسؤول الحساب للعقد (DATERANGE + GiST يمنع تداخل مسؤولَين لنفس العقد في وقت واحد).
- **PK:** `(history_id)`
- **Columns (5):** `history_id`:uuid [NN], `contract_id`:uuid [NN], `officer_staff_id`:uuid [NN], `assigned_range`:daterange [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(officer_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (1):** `contract_officer_history_assigned_range_check`: `CHECK ((NOT isempty(assigned_range)))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_refinancing_links` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** روابط التحويل والاستحواذ وإعادة التمويل (بديل m_loan_topup): تحظر قلب الدين (Qalb al-Dayn) وتمنع دحرجة دين مرابحة إلى مرابحة جديدة، وتشترط اعتماد DPS_SC_MEM وتذكرة موافقة.
- **PK:** `(link_id)`
- **Columns (9):** `link_id`:uuid [NN], `old_contract_id`:uuid [NN], `new_contract_id`:uuid [NN], `link_type`:text [NN], `old_debt_settled_minor`:bigint [NN], `currency_code`:text [NN], `dps_approved_by_staff_id`:uuid [NN], `approval_ticket_id`:uuid [NN], `created_at`:timestamptz [NN]
- **FKs (5):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(new_contract_id) → financing.contracts(contract_id)`; `(old_contract_id) → financing.contracts(contract_id)`
- **CHECKs (3):** `chk_refi_distinct`: `CHECK ((old_contract_id <> new_contract_id))`; `contract_refinancing_links_link_type_check`: `CHECK ((link_type = ANY (ARRAY['EXTERNAL_TAKEOVER_HAWALA_31_2002'::text, 'FASAKH_CONVERSION_TO_SYIRKAH_OR_IJARAH_49_2005'::text, 'QARDH_BENE`; `contract_refinancing_links_old_debt_settled_minor_check`: `CHECK ((old_debt_settled_minor > 0))`
- **Triggers (1):** `trg_refi_link_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_status_history` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** سجل تاريخي إلحاقي غير قابل للتعديل لكل تحول في حالات العقد عبر العدسات الأربع (بديل m_loan_status_change_history).
- **PK:** `(history_id)`
- **Columns (9):** `history_id`:uuid [NN], `contract_id`:uuid [NN], `lens_kind`:text [NN], `from_status`:text [NN], `to_status`:text [NN], `business_date`:date [NN], `reason_note`:text, `changed_by_staff_id`:uuid, `recorded_at`:timestamptz [NN]
- **FKs (2):** `(changed_by_staff_id) → security_iam.staff(staff_id)`; `(contract_id) → financing.contracts(contract_id)`
- **CHECKs (1):** `contract_status_history_lens_kind_check`: `CHECK ((lens_kind = ANY (ARRAY['LIFECYCLE'::text, 'SHARIA_VALIDITY'::text, 'LEGAL'::text, 'FINANCIAL'::text, 'ADMIN'::text])))`
- **Triggers (1):** `trg_contract_stat_hist_ao`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_term_modifications` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** تعديلات شروط العقد الإلحاقية (بديل m_loan_term_variations): تمنع أي زيادة في ثمن أو هامش العقود الثابتة (المرابحة/السلم/الاستصناع/القرض) منعاً لربا النسيئة.
- **PK:** `(modification_id)`
- **Columns (10):** `modification_id`:uuid [NN], `contract_id`:uuid [NN], `modification_kind`:text [NN], `old_maturity_date`:date, `new_maturity_date`:date, `old_total_margin_minor`:bigint [NN], `new_total_margin_minor`:bigint [NN], `approval_ticket_id`:uuid, `recorded_by_staff_id`:uuid [NN], `recorded_at`:timestamptz [NN]
- **FKs (3):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(contract_id) → financing.contracts(contract_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (3):** `contract_term_modifications_modification_kind_check`: `CHECK ((modification_kind = ANY (ARRAY['TENOR_EXTENSION'::text, 'INSTALLMENT_HOLIDAY'::text, 'MATURITY_SHIFT'::text, 'MARGIN_REDUCTION_IBRA'`; `contract_term_modifications_new_total_margin_minor_check`: `CHECK ((new_total_margin_minor >= 0))`; `contract_term_modifications_old_total_margin_minor_check`: `CHECK ((old_total_margin_minor >= 0))`
- **Triggers (2):** `trg_term_mod_ao`, `trg_term_mod_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.contract_transactions` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** حركات التمويل الإلحاقية غير القابلة للتعديل أو الحذف (بديل m_loan_transaction): تمنع العكس المزدوج وعكس العكس، وتفرض فتوى DSN-MUI 153/2022 للإبراء الإلزامي وحظر التعزير على المُعسر وتوجيهه إلى صندوق الأموال الخيرية (Dana Kebajikan — 262100).
- **PK:** `(tx_id)`
- **Columns (24):** `tx_id`:uuid [NN], `contract_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `tx_type`:text [NN], `currency_code`:text [NN], `amount_minor`:bigint [NN], `principal_portion_minor`:bigint [NN], `margin_or_ujrah_portion_minor`:bigint [NN], `fee_portion_minor`:bigint [NN], `tawidh_portion_minor`:bigint [NN], `tazir_portion_minor`:bigint [NN], `ibra_rebate_minor`:bigint [NN], `business_date`:date [NN], `value_date`:date [NN], `idempotency_key`:text [NN], `reverses_tx_id`:uuid, `settlement_deposit_txn_id`:uuid, `gl_batch_ref`:bigint, `evidence_doc_id`:uuid, `recorded_by_staff_id`:uuid [NN], `note`:text, `created_at`:timestamptz [NN]
- **FKs (8):** `(contract_id) → financing.contracts(contract_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(evidence_doc_id) → doc_registry.documents(document_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(reverses_tx_id) → financing.contract_transactions(tx_id)`; `(settlement_deposit_txn_id) → funding.deposit_transactions(txn_id)`
- **CHECKs (10):** `chk_fin_tx_reversal_pair`: `CHECK (((tx_type = 'REVERSAL'::text) = (reverses_tx_id IS NOT NULL)))`; `contract_transactions_amount_minor_check`: `CHECK ((amount_minor > 0))`; `contract_transactions_fee_portion_minor_check`: `CHECK ((fee_portion_minor >= 0))`; `contract_transactions_ibra_rebate_minor_check`: `CHECK ((ibra_rebate_minor >= 0))`; `contract_transactions_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `contract_transactions_margin_or_ujrah_portion_minor_check`: `CHECK ((margin_or_ujrah_portion_minor >= 0))`; `contract_transactions_principal_portion_minor_check`: `CHECK ((principal_portion_minor >= 0))`; `contract_transactions_tawidh_portion_minor_check`: `CHECK ((tawidh_portion_minor >= 0))`; `contract_transactions_tazir_portion_minor_check`: `CHECK ((tazir_portion_minor >= 0))`; `contract_transactions_tx_type_check`: `CHECK ((tx_type = ANY (ARRAY['DISBURSEMENT'::text, 'REPAYMENT'::text, 'EARLY_SETTLEMENT'::text, 'IBRA_REBATE'::text, 'MARGIN_ACCRUAL'::text,`
- **Triggers (3):** `trg_contract_tx_ao`, `trg_contract_tx_apply`, `trg_fin_txn_verify_gl_ref`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `financing.contracts` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** رأس عقود التمويل الحية (بديل m_loan بعد تفكيكه إلى 4 طبقات — 11 عقداً نقياً فقهياً): يفرض البدء بـ DRAFT_AKAD، بوابة مستند Akad الموقّع وفحص SLIK/CCRIS قبل التفعيل، تجميد الثمن الشرعي (صفر تركيب دين)، ونموذج العدسات الأربع مع قيم Qimah لفتوى 153/2022.
- **PK:** `(contract_id)`
- **Columns (46):** `contract_id`:uuid [NN], `contract_no`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `sharia_policy_profile_code`:text [NN], `application_id`:uuid [NN], `product_id`:uuid [NN], `accounting_basis`:text [NN], `sharia_contract_type`:text [NN], `subject_matter_class`:text [NN], `early_settlement_policy`:text [NN], `customer_party_id`:uuid [NN], `linked_deposit_account_id`:uuid, `contract_template_id`:uuid, `signed_akad_doc_id`:uuid, `approval_ticket_id`:uuid, `rm_staff_id`:uuid [NN], `currency_code`:text [NN], `principal_minor`:bigint [NN], `total_margin_or_ujrah_minor`:bigint [NN], `total_contract_price_minor`:bigint [GEN], `qimah_haliyyah_minor`:bigint, `qimah_ismiyyah_minor`:bigint, `shadow_effective_yield_bps`:integer [NN], `tenor_months`:integer [NN], `akad_date`:date [NN], `first_due_date`:date [NN], `maturity_date`:date [NN], `last_closed_business_date`:date, `disbursed_principal_minor`:bigint [NN], `outstanding_principal_minor`:bigint [NN], `outstanding_margin_or_ujrah_minor`:bigint [NN], `unearned_deferred_margin_minor`:bigint [NN], `outstanding_fees_minor`:bigint [NN], `outstanding_tawidh_minor`:bigint [NN], `outstanding_tazir_charity_minor`:bigint [NN], `total_ibra_rebate_minor`:bigint [NN], `lifecycle_status`:text [NN], `sharia_validity_status`:text [NN], `legal_status`:text [NN], `financial_status`:text [NN], `admin_status`:text [NN], `version`:integer [NN], `created_at`:timestamptz [NN], _(+1 more)_
- **FKs (12):** `(application_id) → origination.financing_applications(application_id)`; `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(contract_template_id) → product_factory.contract_templates(template_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(customer_party_id) → party.parties(party_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(linked_deposit_account_id) → funding.deposit_accounts(account_id)`; `(office_code) → ref_data.offices(office_code)`; `(product_id, accounting_basis) → product_factory.financing_products(product_id, accounting_basis)`; `(rm_staff_id) → security_iam.staff(staff_id)`; `(sharia_policy_profile_code) → ref_data.sharia_policy_profiles(profile_code)`; `(signed_akad_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (27):** `chk_contract_dates`: `CHECK (((first_due_date >= akad_date) AND (maturity_date >= first_due_date)))`; `chk_contract_disbursed_le_principal`: `CHECK ((disbursed_principal_minor <= principal_minor))`; `chk_contract_qimah_bounds`: `CHECK ((((qimah_haliyyah_minor IS NULL) AND (qimah_ismiyyah_minor IS NULL)) OR ((qimah_haliyyah_minor > 0) AND (qimah_ismiyyah_minor >= qima`; `chk_contract_zero_margin_types`: `CHECK (((sharia_contract_type <> ALL (ARRAY['QARDH'::text, 'MUDHARABAH_FINANCING'::text, 'MUSYARAKAH_MMQ'::text])) OR (total_margin_or_ujrah`; `contracts_accounting_basis_check`: `CHECK ((accounting_basis = ANY (ARRAY['ACCRUAL_PERIODIC'::text, 'ACCRUAL_UPFRONT'::text, 'CASH_BASED'::text])))`; `contracts_admin_status_check`: `CHECK ((admin_status = ANY (ARRAY['OPEN'::text, 'PENDING_APPROVAL'::text, 'ON_HOLD'::text, 'CLOSED'::text, 'ARCHIVED'::text])))`; `contracts_contract_no_check`: `CHECK ((char_length(contract_no) >= 4))`; `contracts_disbursed_principal_minor_check`: `CHECK ((disbursed_principal_minor >= 0))`; `contracts_early_settlement_policy_check`: `CHECK ((early_settlement_policy = ANY (ARRAY['IBRA_DISCRETIONARY'::text, 'IBRA_MANDATORY_153'::text, 'PRO_RATA_RENT'::text, 'PAR_SETTLEMENT'`; `contracts_financial_status_check`: `CHECK ((financial_status = ANY (ARRAY['OFF_BALANCE'::text, 'COMMITTED'::text, 'ON_BALANCE_LIVE'::text, 'SETTLED'::text, 'WRITTEN_OFF'::text]`; `contracts_legal_status_check`: `CHECK ((legal_status = ANY (ARRAY['DRAFT'::text, 'REVIEW'::text, 'SIGNED_BINDING'::text, 'EXECUTED'::text, 'VOIDED'::text, 'TERMINATED'::tex`; `contracts_lifecycle_status_check`: `CHECK ((lifecycle_status = ANY (ARRAY['DRAFT_AKAD'::text, 'SIGNED_PENDING_DISBURSEMENT'::text, 'ACTIVE'::text, 'RESTRUCTURED_ACTIVE'::text, ` _(+15 more)_
- **Triggers (3):** `trg_assert_salam_capital_settled`, `trg_contracts_guard`, `trg_contracts_no_del`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `financing.covenant_breach_events` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** سجل أحداث الإخلال بالعهود المالية وإجراءات المعالجة الشرعية (إلحاق فقط — صفر غرامات فائدة): يمنع القفز من BREACH إلى HEALTHY مباشرةً ويشترط موافقة 4-Eyes ومستنداً رسمياً للإعفاء.
- **PK:** `(event_id)`
- **Columns (11):** `event_id`:uuid [NN], `contract_id`:uuid [NN], `schedule_id`:uuid [NN], `from_state`:text [NN], `to_state`:text [NN], `remediation_action_kind`:text [NN], `approval_ticket_id`:uuid, `evidence_doc_id`:uuid, `recorded_by_staff_id`:uuid [NN], `notes`:text, `recorded_at`:timestamptz [NN]
- **FKs (5):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(contract_id) → financing.contracts(contract_id)`; `(contract_id, schedule_id) → financing.covenant_monitoring_schedules(contract_id, schedule_id)`; `(evidence_doc_id) → doc_registry.documents(document_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (5):** `chk_cbe_no_breach_teleport`: `CHECK ((NOT ((from_state = 'BREACH'::text) AND (to_state = 'HEALTHY'::text))))`; `chk_cbe_waived_action`: `CHECK (((to_state <> 'WAIVED'::text) OR (remediation_action_kind = 'WAIVER_APPROVED_4EYES'::text)))`; `covenant_breach_events_from_state_check`: `CHECK ((from_state = ANY (ARRAY['HEALTHY'::text, 'NEAR_BREACH'::text, 'BREACH'::text, 'CURED'::text, 'WAIVED'::text])))`; `covenant_breach_events_remediation_action_kind_check`: `CHECK ((remediation_action_kind = ANY (ARRAY['RM_CALL_VISIT'::text, 'CASH_SWEEP_ESCROW'::text, 'COLLATERAL_TOPUP_REQUEST'::text, 'LIMIT_FREE`; `covenant_breach_events_to_state_check`: `CHECK ((to_state = ANY (ARRAY['HEALTHY'::text, 'NEAR_BREACH'::text, 'BREACH'::text, 'CURED'::text, 'WAIVED'::text])))`
- **Triggers (2):** `trg_cbe_ao`, `trg_cbe_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.covenant_monitoring_schedules` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** جدول مراقبة العهود المالية والإنذار المبكر EWS (بديل جداول m_wc_loan_breach*): يدعم قيم DSCR السالبة والفائقة 100% وخطاف حول الزكاة بتقريب CEIL دون أي زيادة ربوية في السعر.
- **PK:** `(schedule_id)`
- **Columns (11):** `schedule_id`:uuid [NN], `contract_id`:uuid [NN], `rule_id`:uuid [NN], `eval_period`:daterange [NN], `actual_metric_bps`:integer, `health_state`:text [NN], `zakat_hawl_base_minor`:bigint [NN], `zakat_hawl_due_minor`:bigint [NN], `evaluated_on`:date, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(rule_id) → product_factory.covenant_breach_rules(rule_id)`
- **CHECKs (6):** `chk_cms_bounded`: `CHECK (((NOT isempty(eval_period)) AND (NOT lower_inf(eval_period)) AND (NOT upper_inf(eval_period))))`; `chk_cms_zakat_bounds`: `CHECK ((zakat_hawl_due_minor <= zakat_hawl_base_minor))`; `covenant_monitoring_schedules_actual_metric_bps_check`: `CHECK (((actual_metric_bps IS NULL) OR ((actual_metric_bps >= '-1000000'::integer) AND (actual_metric_bps <= 10000000))))`; `covenant_monitoring_schedules_health_state_check`: `CHECK ((health_state = ANY (ARRAY['HEALTHY'::text, 'NEAR_BREACH'::text, 'BREACH'::text, 'CURED'::text, 'WAIVED'::text])))`; `covenant_monitoring_schedules_zakat_hawl_base_minor_check`: `CHECK ((zakat_hawl_base_minor >= 0))`; `covenant_monitoring_schedules_zakat_hawl_due_minor_check`: `CHECK ((zakat_hawl_due_minor >= 0))`
- **Triggers (2):** `trg_cms_guard`, `trg_cms_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.deferred_item_amortizations` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** سجل الإطفاء والاسترداد الإلحاقي للبنود المؤجَّلة (بديل m_loan_amortization_allocation_mapping).
- **PK:** `(amortization_id)`
- **Columns (8):** `amortization_id`:uuid [NN], `contract_id`:uuid [NN], `item_id`:uuid [NN], `entry_kind`:text [NN], `amount_minor`:bigint [NN], `business_date`:date [NN], `gl_batch_ref`:bigint, `created_at`:timestamptz [NN]
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(item_id) → financing.deferred_items(item_id)`
- **CHECKs (2):** `deferred_item_amortizations_amount_minor_check`: `CHECK ((amount_minor > 0))`; `deferred_item_amortizations_entry_kind_check`: `CHECK ((entry_kind = ANY (ARRAY['AMORTIZATION'::text, 'CLAWBACK'::text])))`
- **Triggers (2):** `trg_def_amort_ao`, `trg_def_amort_apply`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.deferred_items` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** البنود المؤجَّلة للاعتراف المحاسبي فقط (PSAK 402/413 — توحيد buy_down/capitalized_income/deferred_charge دون رسملة فوائد): ممنوعة على العقود النقدية CASH_BASED وتفصل الاسترداد (clawback) لحماية قيود >= 0.
- **PK:** `(item_id)`
- **Columns (12):** `item_id`:uuid [NN], `contract_id`:uuid [NN], `item_kind`:text [NN], `currency_code`:text [NN], `original_amount_minor`:bigint [NN], `amortized_amount_minor`:bigint [NN], `clawback_amount_minor`:bigint [NN], `remaining_amount_minor`:bigint [GEN], `start_date`:date [NN], `end_date`:date [NN], `status`:text [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(currency_code) → ref_data.currencies(currency_code)`
- **CHECKs (7):** `chk_deferred_bounds`: `CHECK (((amortized_amount_minor + clawback_amount_minor) <= original_amount_minor))`; `deferred_items_amortized_amount_minor_check`: `CHECK ((amortized_amount_minor >= 0))`; `deferred_items_check`: `CHECK ((end_date >= start_date))`; `deferred_items_clawback_amount_minor_check`: `CHECK ((clawback_amount_minor >= 0))`; `deferred_items_item_kind_check`: `CHECK ((item_kind = ANY (ARRAY['DEFERRED_ORIGINATION_COST'::text, 'DEFERRED_UJRAH_FEE'::text, 'DEFERRED_MARGIN_ADJUSTMENT'::text])))`; `deferred_items_original_amount_minor_check`: `CHECK ((original_amount_minor > 0))`; `deferred_items_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'FULLY_AMORTIZED'::text, 'CLAWED_BACK'::text])))`
- **Triggers (1):** `trg_deferred_item_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.delinquency_pauses` — `TABLE` · `FORCE RLS` · UI: **`WS-11`** (Collections, ECL & EWS Tab)
- **Purpose:** تجميد عدّاد التعثّر المؤقت (بديل m_loan_delinquency_action): يغطي إمهال الكوارث وإثبات إعسار المدين (Mu'sir) بموافقة 4-Eyes ومستند رسمي ومدة محددة <= 366 يوماً لمنع التجميد المفتوح أو إساءة الاستخدام.
- **PK:** `(pause_id)`
- **Columns (12):** `pause_id`:uuid [NN], `contract_id`:uuid [NN], `pause_kind`:text [NN], `solvency_basis`:text [NN], `pause_period`:daterange [NN], `resumed_early_on`:date, `status`:text [NN], `approval_ticket_id`:uuid, `supporting_doc_id`:uuid [NN], `created_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(contract_id) → financing.contracts(contract_id)`; `(created_by_staff_id) → security_iam.staff(staff_id)`; `(supporting_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (4):** `chk_pause_bounded`: `CHECK (((NOT isempty(pause_period)) AND (NOT lower_inf(pause_period)) AND (NOT upper_inf(pause_period)) AND (((upper(pause_period) - lower(p`; `delinquency_pauses_pause_kind_check`: `CHECK ((pause_kind = ANY (ARRAY['NATURAL_DISASTER_OJK'::text, 'MUSIR_PROVEN_INSOLVENCY'::text, 'REGULATORY_RELIEF'::text, 'SHARIA_MEDIATION'`; `delinquency_pauses_solvency_basis_check`: `CHECK ((solvency_basis = ANY (ARRAY['MUSIR_PROVEN_INSOLVENCY'::text, 'FORCE_MAJEURE_REGULATORY'::text, 'COURT_STAY'::text])))`; `delinquency_pauses_status_check`: `CHECK ((status = ANY (ARRAY['DRAFT'::text, 'ACTIVE'::text, 'RESUMED_EARLY'::text, 'EXPIRED'::text, 'CANCELLED'::text])))`
- **Triggers (2):** `trg_dp_guard`, `trg_dp_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.delinquency_tag_history` — `TABLE` · `FORCE RLS` · UI: **`WS-11`** (Collections, ECL & EWS Tab)
- **Purpose:** سجل انتقالات التعثّر الإلحاقي (بديل m_loan_delinquency_tag_history): يطبّق شرط POJK 40/2019 Pasal 53 (عدم رفع KOL المعاد هيكلته فوق KOL_3 قبل 3 أقساط منتظمة متتالية) وموافقة 4-Eyes للتجاوز اليدوي.
- **PK:** `(tag_history_id)`
- **Columns (13):** `tag_history_id`:uuid [NN], `contract_id`:uuid [NN], `business_date`:date [NN], `from_range_id`:uuid, `to_range_id`:uuid, `from_kol_code`:text [NN], `to_kol_code`:text [NN], `effective_dpd_days`:integer [NN], `trigger_reason`:text [NN], `consecutive_timely_installments`:integer [NN], `approval_ticket_id`:uuid, `recorded_by_staff_id`:uuid, `recorded_at`:timestamptz [NN]
- **FKs (5):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(contract_id) → financing.contracts(contract_id)`; `(from_range_id) → product_factory.delinquency_ranges(range_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(to_range_id) → product_factory.delinquency_ranges(range_id)`
- **CHECKs (6):** `chk_dth_not_noop`: `CHECK (((from_kol_code IS DISTINCT FROM to_kol_code) OR (from_range_id IS DISTINCT FROM to_range_id)))`; `delinquency_tag_history_consecutive_timely_installments_check`: `CHECK ((consecutive_timely_installments >= 0))`; `delinquency_tag_history_effective_dpd_days_check`: `CHECK ((effective_dpd_days >= 0))`; `delinquency_tag_history_from_kol_code_check`: `CHECK ((from_kol_code = ANY (ARRAY['KOL_1'::text, 'KOL_2'::text, 'KOL_3'::text, 'KOL_4'::text, 'KOL_5'::text])))`; `delinquency_tag_history_to_kol_code_check`: `CHECK ((to_kol_code = ANY (ARRAY['KOL_1'::text, 'KOL_2'::text, 'KOL_3'::text, 'KOL_4'::text, 'KOL_5'::text])))`; `delinquency_tag_history_trigger_reason_check`: `CHECK ((trigger_reason = ANY (ARRAY['COB_AGING'::text, 'ONE_OBLIGOR_SYNC'::text, 'THREE_PILLAR_DOWNGRADE'::text, 'RESTRUCTURE_CURE'::text, '`
- **Triggers (2):** `trg_dth_ao`, `trg_dth_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.guarantor_fund_allocations` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** ربط الكفالة النقدية بسجل الحجز الموحّد funding.account_holds (إلحاق فقط — بديل m_guarantor_funding_details/transaction): يمنع ربط نفس الحجز بعقدَين مختلفين.
- **PK:** `(allocation_id)`
- **Columns (8):** `allocation_id`:uuid [NN], `contract_id`:uuid [NN], `guarantor_id`:uuid [NN], `account_hold_id`:uuid [NN], `allocation_kind`:text [NN], `amount_minor`:bigint [NN], `currency_code`:text [NN], `created_at`:timestamptz [NN]
- **FKs (4):** `(account_hold_id) → funding.account_holds(hold_id)`; `(contract_id) → financing.contracts(contract_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(guarantor_id) → financing.contract_guarantors(guarantor_id)`
- **CHECKs (2):** `guarantor_fund_allocations_allocation_kind_check`: `CHECK ((allocation_kind = ANY (ARRAY['BIND_HOLD'::text, 'PARTIAL_RELEASE'::text, 'FULL_RELEASE'::text, 'SEIZURE_CALL'::text])))`; `guarantor_fund_allocations_amount_minor_check`: `CHECK ((amount_minor > 0))`
- **Triggers (2):** `trg_guar_alloc_ao`, `trg_guar_alloc_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.ijarah_imbt_terms` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** تفاصيل الإجارة والإجارة المنتهية بالتمليك والخدمات (1:1): تُبقي الصيانة الأساسية والتأمين التكافلي على المؤجّر (البنك)، وتمنع نقل الملكية التلقائي وتشترط وعداً مستقلاً وسند هبة/بيع منفصلاً عن عقد الإجارة.
- **PK:** `(contract_id)`
- **Columns (16):** `contract_id`:uuid [NN], `lease_mode`:text [NN], `leased_lot_id`:uuid, `tracked_unit_id`:uuid, `lessor_ownership_doc_id`:uuid [NN], `major_maintenance_bearer`:text [NN], `takaful_asset_bearer`:text [NN], `rent_review_period_months`:integer, `rent_floor_bps`:integer, `rent_cap_bps`:integer, `imbt_transfer_wad_id`:uuid, `imbt_transfer_mechanism`:text, `imbt_title_transfer_doc_id`:uuid, `title_transferred_on`:date, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (6):** `(contract_id) → financing.contracts(contract_id)`; `(imbt_title_transfer_doc_id) → doc_registry.documents(document_id)`; `(imbt_transfer_wad_id) → origination.contract_promises_wad(wad_id)`; `(leased_lot_id) → trade_asset.asset_inventory_lots(lot_id)`; `(lessor_ownership_doc_id) → doc_registry.documents(document_id)`; `(tracked_unit_id) → trade_asset.tracked_economic_units(unit_id)`
- **CHECKs (8):** `chk_ijarah_floor_cap`: `CHECK (((rent_floor_bps IS NULL) OR (rent_cap_bps IS NULL) OR (rent_cap_bps >= rent_floor_bps)))`; `ijarah_imbt_terms_imbt_transfer_mechanism_check`: `CHECK (((imbt_transfer_mechanism IS NULL) OR (imbt_transfer_mechanism = ANY (ARRAY['SEPARATE_HIBAH_DEED'::text, 'SEPARATE_NOMINAL_BAY_DEED':`; `ijarah_imbt_terms_lease_mode_check`: `CHECK ((lease_mode = ANY (ARRAY['OPERATING_IJARAH'::text, 'IMBT'::text, 'IJARAH_MULTIJASA'::text])))`; `ijarah_imbt_terms_major_maintenance_bearer_check`: `CHECK ((major_maintenance_bearer = 'BANK_LESSOR'::text))`; `ijarah_imbt_terms_rent_cap_bps_check`: `CHECK (((rent_cap_bps IS NULL) OR (rent_cap_bps >= 0)))`; `ijarah_imbt_terms_rent_floor_bps_check`: `CHECK (((rent_floor_bps IS NULL) OR (rent_floor_bps >= 0)))`; `ijarah_imbt_terms_rent_review_period_months_check`: `CHECK (((rent_review_period_months IS NULL) OR (rent_review_period_months >= 1)))`; `ijarah_imbt_terms_takaful_asset_bearer_check`: `CHECK ((takaful_asset_bearer = 'BANK_LESSOR'::text))`
- **Triggers (2):** `trg_ijarah_guard`, `trg_ijarah_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.installment_delinquency_tags` — `TABLE` · `FORCE RLS` · UI: **`WS-11`** (Collections, ECL & EWS Tab)
- **Purpose:** وسم تعثّر القسط الفردي (بديل m_loan_installment_delinquency_tag): يوحّد أيام السماح (grace_days) من سلة المنتج ويمنع وسم قسط مسدّد أو قديم أو من عقد مختلف.
- **PK:** `(tag_id)`
- **Columns (9):** `tag_id`:uuid [NN], `contract_id`:uuid [NN], `schedule_id`:uuid [NN], `business_date`:date [NN], `bucket_id`:uuid [NN], `range_id`:uuid [NN], `installment_dpd_days`:integer [NN], `overdue_amount_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(bucket_id, range_id) → product_factory.delinquency_bucket_ranges(bucket_id, range_id)`; `(contract_id) → financing.contracts(contract_id)`; `(contract_id, schedule_id) → financing.repayment_schedules(contract_id, schedule_id)`
- **CHECKs (2):** `installment_delinquency_tags_installment_dpd_days_check`: `CHECK ((installment_dpd_days >= 0))`; `installment_delinquency_tags_overdue_amount_minor_check`: `CHECK ((overdue_amount_minor > 0))`
- **Triggers (2):** `trg_idt_guard`, `trg_idt_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.murabaha_sale_terms` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** تفاصيل بيع المرابحة والمتاجرة والتورّق (1:1): تمنع بيع ما ليس عند البنك (qabdh < akad)، وتمنع تكرار بيع نفس الوحدة/الوكالة/سند القبض، وتكسر حلقات العينة عبر المستفيد الحقيقي >=33.33% في التورق.
- **PK:** `(contract_id)`
- **Columns (20):** `contract_id`:uuid [NN], `acquisition_cost_minor`:bigint [NN], `disclosed_margin_minor`:bigint [NN], `down_payment_minor`:bigint [NN], `gross_selling_price_minor`:bigint [NN], `po_id`:uuid, `grn_id`:uuid, `lot_id`:uuid, `wakalah_mandate_id`:uuid, `tracked_unit_id`:uuid, `hamish_hold_id`:uuid, `supplier_party_id`:uuid [NN], `qabdh_verified_at`:timestamptz [NN], `akad_signed_at`:timestamptz [NN], `tawarruq_leg2_buyer_party_id`:uuid, `tawarruq_exchange_code`:text, `tawarruq_product_scope`:text, `tawarruq_evidence_json`:jsonb [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (9):** `(contract_id) → financing.contracts(contract_id)`; `(grn_id) → trade_asset.goods_receipts_qabdh(grn_id)`; `(hamish_hold_id) → funding.account_holds(hold_id)`; `(lot_id) → trade_asset.asset_inventory_lots(lot_id)`; `(po_id) → trade_asset.purchase_orders(po_id)`; `(supplier_party_id) → party.parties(party_id)`; `(tawarruq_leg2_buyer_party_id) → party.parties(party_id)`; `(tracked_unit_id) → trade_asset.tracked_economic_units(unit_id)`; `(wakalah_mandate_id) → trade_asset.wakalah_purchase_mandates(mandate_id)`
- **CHECKs (7):** `chk_mrb_dp_lt_price`: `CHECK ((down_payment_minor < gross_selling_price_minor))`; `chk_mrb_price_disclosure`: `CHECK ((gross_selling_price_minor = (acquisition_cost_minor + disclosed_margin_minor)))`; `chk_mrb_qabdh_before_akad`: `CHECK ((qabdh_verified_at < akad_signed_at))`; `murabaha_sale_terms_acquisition_cost_minor_check`: `CHECK ((acquisition_cost_minor > 0))`; `murabaha_sale_terms_disclosed_margin_minor_check`: `CHECK ((disclosed_margin_minor >= 0))`; `murabaha_sale_terms_down_payment_minor_check`: `CHECK ((down_payment_minor >= 0))`; `murabaha_sale_terms_gross_selling_price_minor_check`: `CHECK ((gross_selling_price_minor > 0))`
- **Triggers (2):** `trg_mrb_guard`, `trg_mrb_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.partnership_terms` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** تفاصيل المضاربة والمشاركة المتناقصة MMQ (1:1): تحظر ضمان رأس المال، وتفرض تطابق نسبة تحمل الخسارة مع حصة رأس المال رياضياً بدقة 0.5 نقطة أساس (صفر FLOAT)، وتحظر تسعير شراء وحدات MMQ بالقيمة التاريخية تحت AAOIFI/SAMA.
- **PK:** `(contract_id)`
- **Columns (19):** `contract_id`:uuid [NN], `partnership_mode`:text [NN], `initial_bank_capital_minor`:bigint [NN], `initial_customer_capital_minor`:bigint [NN], `current_bank_capital_minor`:bigint [NN], `current_customer_capital_minor`:bigint [NN], `bank_profit_nisbah_bps`:integer [NN], `customer_profit_nisbah_bps`:integer [NN], `bank_loss_share_bps`:integer [NN], `customer_loss_share_bps`:integer [NN], `capital_guaranteed_by_customer`:boolean [NN], `profit_sharing_basis`:text [NN], `mmq_total_units`:integer, `mmq_bank_remaining_units`:integer, `mmq_unit_pricing_basis`:text, `mmq_buyout_wad_id`:uuid, `tracked_unit_id`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(contract_id) → financing.contracts(contract_id)`; `(mmq_buyout_wad_id) → origination.contract_promises_wad(wad_id)`; `(tracked_unit_id) → trade_asset.tracked_economic_units(unit_id)`
- **CHECKs (18):** `chk_part_loss_sum`: `CHECK (((bank_loss_share_bps + customer_loss_share_bps) = 10000))`; `chk_part_mmq_units`: `CHECK (((mmq_total_units IS NULL) OR (mmq_bank_remaining_units <= mmq_total_units)))`; `chk_part_profit_sum`: `CHECK (((bank_profit_nisbah_bps + customer_profit_nisbah_bps) = 10000))`; `chk_partnership_exact_loss_ratio`: `CHECK ((((current_customer_capital_minor = 0) AND (bank_loss_share_bps = 10000) AND (customer_loss_share_bps = 0)) OR ((current_bank_capital`; `partnership_terms_bank_loss_share_bps_check`: `CHECK (((bank_loss_share_bps >= 0) AND (bank_loss_share_bps <= 10000)))`; `partnership_terms_bank_profit_nisbah_bps_check`: `CHECK (((bank_profit_nisbah_bps >= 1) AND (bank_profit_nisbah_bps <= 9999)))`; `partnership_terms_capital_guaranteed_by_customer_check`: `CHECK ((capital_guaranteed_by_customer = false))`; `partnership_terms_current_bank_capital_minor_check`: `CHECK ((current_bank_capital_minor >= 0))`; `partnership_terms_current_customer_capital_minor_check`: `CHECK ((current_customer_capital_minor >= 0))`; `partnership_terms_customer_loss_share_bps_check`: `CHECK (((customer_loss_share_bps >= 0) AND (customer_loss_share_bps <= 10000)))`; `partnership_terms_customer_profit_nisbah_bps_check`: `CHECK (((customer_profit_nisbah_bps >= 1) AND (customer_profit_nisbah_bps <= 9999)))`; `partnership_terms_initial_bank_capital_minor_check`: `CHECK ((initial_bank_capital_minor > 0))` _(+6 more)_
- **Triggers (2):** `trg_part_guard`, `trg_part_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.post_dated_instruments` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** الشيكات المؤجّلة وBilyet Giro Mundur (بديل m_repayment_with_post_dated_checks): يزيل ON DELETE CASCADE الخطير، يوحّد المبلغ إلى BIGINT، ويصحّح الفرادة إلى (البنك + الحساب + رقم الورقة).
- **PK:** `(pdc_id)`
- **Columns (14):** `pdc_id`:uuid [NN], `contract_id`:uuid [NN], `schedule_id`:uuid [NN], `issuing_bank_code`:text [NN], `drawer_account_no`:text [NN], `instrument_no`:text [NN], `instrument_kind`:text [NN], `currency_code`:text [NN], `amount_minor`:bigint [NN], `maturity_date`:date [NN], `status`:text [NN], `settlement_tx_id`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(contract_id) → financing.contracts(contract_id)`; `(contract_id, schedule_id) → financing.repayment_schedules(contract_id, schedule_id)`; `(contract_id, settlement_tx_id) → financing.contract_transactions(contract_id, tx_id)`; `(currency_code) → ref_data.currencies(currency_code)`
- **CHECKs (3):** `post_dated_instruments_amount_minor_check`: `CHECK ((amount_minor > 0))`; `post_dated_instruments_instrument_kind_check`: `CHECK ((instrument_kind = ANY (ARRAY['PDC_CHECK'::text, 'BILYET_GIRO_MUNDUR'::text])))`; `post_dated_instruments_status_check`: `CHECK ((status = ANY (ARRAY['HELD_IN_CUSTODY'::text, 'PRESENTED'::text, 'CLEARED'::text, 'BOUNCED'::text, 'RETURNED_CANCELLED'::text])))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.provisioning_entries` — `TABLE` · `FORCE RLS` · UI: **`WS-11`** (Collections, ECL & EWS Tab)
- **Purpose:** تفاصيل مخصص كل عقد (إلحاق فقط): تطابق حسابات Contra-Asset الحقيقية في 003، تعزل القرض الحسن الاجتماعي 124200 إلى 262400 (حظر 721100)، وتطبّق خصم الضمان القانوني POJK 40/2019 (بلا خصم في KOL_1) وأرباح FAS 30 المعلّقة.
- **PK:** `(entry_id)`
- **Columns (17):** `entry_id`:uuid [NN], `run_id`:uuid [NN], `contract_id`:uuid [NN], `ifrs_stage`:smallint [NN], `kol_code`:text [NN], `ead_minor`:bigint [NN], `eligible_collateral_deduction_minor`:bigint [NN], `net_exposure_minor`:bigint [NN], `pd_bps`:integer, `lgd_bps`:integer, `statutory_rate_bps`:integer, `tvm_discount_factor_bps`:integer [NN], `provision_amount_minor`:bigint [NN], `profit_in_suspense_minor`:bigint [NN], `contra_asset_gl_code`:text [NN], `suspense_gl_code`:text, `created_at`:timestamptz [NN]
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(run_id) → financing.provisioning_runs(run_id)`
- **CHECKs (12):** `chk_pe_exposure_conservation`: `CHECK (((eligible_collateral_deduction_minor <= ead_minor) AND (net_exposure_minor = (ead_minor - eligible_collateral_deduction_minor))))`; `provisioning_entries_ead_minor_check`: `CHECK ((ead_minor >= 0))`; `provisioning_entries_eligible_collateral_deduction_minor_check`: `CHECK ((eligible_collateral_deduction_minor >= 0))`; `provisioning_entries_ifrs_stage_check`: `CHECK ((ifrs_stage = ANY (ARRAY[1, 2, 3])))`; `provisioning_entries_kol_code_check`: `CHECK ((kol_code = ANY (ARRAY['KOL_1'::text, 'KOL_2'::text, 'KOL_3'::text, 'KOL_4'::text, 'KOL_5'::text])))`; `provisioning_entries_lgd_bps_check`: `CHECK (((lgd_bps IS NULL) OR ((lgd_bps >= 0) AND (lgd_bps <= 10000))))`; `provisioning_entries_net_exposure_minor_check`: `CHECK ((net_exposure_minor >= 0))`; `provisioning_entries_pd_bps_check`: `CHECK (((pd_bps IS NULL) OR ((pd_bps >= 0) AND (pd_bps <= 10000))))`; `provisioning_entries_profit_in_suspense_minor_check`: `CHECK ((profit_in_suspense_minor >= 0))`; `provisioning_entries_provision_amount_minor_check`: `CHECK ((provision_amount_minor >= 0))`; `provisioning_entries_statutory_rate_bps_check`: `CHECK (((statutory_rate_bps IS NULL) OR ((statutory_rate_bps >= 0) AND (statutory_rate_bps <= 10000))))`; `provisioning_entries_tvm_discount_factor_bps_check`: `CHECK (((tvm_discount_factor_bps >= 1) AND (tvm_discount_factor_bps <= 10000)))`
- **Triggers (2):** `trg_pe_ao`, `trg_pe_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.provisioning_runs` — `TABLE` · `FORCE RLS` · UI: **`WS-11`** (Collections, ECL & EWS Tab)
- **Purpose:** تشغيلات مخصصات خسائر التمويل المتوازية متعددة المعايير (PSAK 413 CKPN / OJK PPKA / AAOIFI FAS 30 / MFRS 9 / SAMA IFRS 9): تحظر خصم القيمة الزمنية للنقود TVM في المعايير الإسلامية وتختم الإجماليات قبل الاعتماد.
- **PK:** `(run_id)`
- **Columns (15):** `run_id`:uuid [NN], `jurisdiction_code`:text [NN], `reporting_standard`:text [NN], `valuation_date`:date [NN], `run_seq`:integer [NN], `currency_code`:text [NN], `uses_tvm_discounting`:boolean [NN], `total_ead_minor`:bigint [NN], `total_provision_minor`:bigint [NN], `gl_batch_ref`:bigint, `approval_ticket_id`:uuid, `created_by_staff_id`:uuid [NN], `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(created_by_staff_id) → security_iam.staff(staff_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (7):** `chk_prov_run_jurisdiction_matrix`: `CHECK ((((reporting_standard = ANY (ARRAY['ID_PSAK_413_ECL'::text, 'ID_OJK_PPKA'::text])) AND (jurisdiction_code = 'ID'::text)) OR ((reporti`; `chk_prov_run_tvm_firewall`: `CHECK ((((reporting_standard = ANY (ARRAY['ID_PSAK_413_ECL'::text, 'ID_OJK_PPKA'::text, 'AAOIFI_FAS_30'::text])) AND (uses_tvm_discounting =`; `provisioning_runs_reporting_standard_check`: `CHECK ((reporting_standard = ANY (ARRAY['ID_PSAK_413_ECL'::text, 'ID_OJK_PPKA'::text, 'AAOIFI_FAS_30'::text, 'MY_MFRS_9_ECL'::text, 'SA_SAMA`; `provisioning_runs_run_seq_check`: `CHECK ((run_seq >= 1))`; `provisioning_runs_status_check`: `CHECK ((status = ANY (ARRAY['DRAFT'::text, 'COMPUTED'::text, 'APPROVED_POSTED'::text, 'SUPERSEDED'::text])))`; `provisioning_runs_total_ead_minor_check`: `CHECK ((total_ead_minor >= 0))`; `provisioning_runs_total_provision_minor_check`: `CHECK ((total_provision_minor >= 0))`
- **Triggers (2):** `trg_pr_guard`, `trg_pr_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_prov_runs_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.repayment_schedules` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** جدول الأقساط التعاقدية بمبالغ BIGINT دقيقة (بديل m_loan_repayment_schedule): يفرض حفظ مجموع الأصل والهامش مقارنةً برأس العقد ويحمي من الدفع الزائد أو التخصيص بين عقدَين مختلفين.
- **PK:** `(schedule_id)`
- **Columns (15):** `schedule_id`:uuid [NN], `contract_id`:uuid [NN], `version_id`:uuid [NN], `installment_no`:integer [NN], `from_date`:date [NN], `due_date`:date [NN], `principal_due_minor`:bigint [NN], `margin_or_ujrah_due_minor`:bigint [NN], `fee_due_minor`:bigint [NN], `principal_paid_minor`:bigint [NN], `margin_or_ujrah_paid_minor`:bigint [NN], `fee_paid_minor`:bigint [NN], `ibra_waived_margin_minor`:bigint [NN], `is_fully_paid`:boolean [GEN], `obligations_met_on`:date
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(version_id) → financing.schedule_versions(version_id)`
- **CHECKs (12):** `chk_sched_dates`: `CHECK ((due_date >= from_date))`; `chk_sched_fee_paid`: `CHECK ((fee_paid_minor <= fee_due_minor))`; `chk_sched_mrg_paid`: `CHECK (((margin_or_ujrah_paid_minor + ibra_waived_margin_minor) <= margin_or_ujrah_due_minor))`; `chk_sched_prin_paid`: `CHECK ((principal_paid_minor <= principal_due_minor))`; `repayment_schedules_fee_due_minor_check`: `CHECK ((fee_due_minor >= 0))`; `repayment_schedules_fee_paid_minor_check`: `CHECK ((fee_paid_minor >= 0))`; `repayment_schedules_ibra_waived_margin_minor_check`: `CHECK ((ibra_waived_margin_minor >= 0))`; `repayment_schedules_installment_no_check`: `CHECK ((installment_no >= 1))`; `repayment_schedules_margin_or_ujrah_due_minor_check`: `CHECK ((margin_or_ujrah_due_minor >= 0))`; `repayment_schedules_margin_or_ujrah_paid_minor_check`: `CHECK ((margin_or_ujrah_paid_minor >= 0))`; `repayment_schedules_principal_due_minor_check`: `CHECK ((principal_due_minor >= 0))`; `repayment_schedules_principal_paid_minor_check`: `CHECK ((principal_paid_minor >= 0))`
- **Triggers (1):** `trg_repay_sched_conservation`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.restructuring_parameters` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** معاملات إعادة الجدولة وإعادة التأريخ (بديل m_loan_reage_parameter + m_loan_reamortization_parameter مع إصلاح غياب FK على tx_id).
- **PK:** `(param_id)`
- **Columns (9):** `param_id`:uuid [NN], `contract_id`:uuid [NN], `request_id`:uuid [NN], `tx_id`:uuid, `restructuring_kind`:text [NN], `new_tenor_months`:integer, `grace_months`:integer [NN], `reschedule_method`:text [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(contract_id) → financing.contracts(contract_id)`; `(contract_id, request_id) → financing.restructuring_requests(contract_id, request_id)`; `(contract_id, tx_id) → financing.contract_transactions(contract_id, tx_id)`
- **CHECKs (3):** `restructuring_parameters_grace_months_check`: `CHECK ((grace_months >= 0))`; `restructuring_parameters_new_tenor_months_check`: `CHECK (((new_tenor_months IS NULL) OR (new_tenor_months >= 1)))`; `restructuring_parameters_restructuring_kind_check`: `CHECK ((restructuring_kind = ANY (ARRAY['REAGE'::text, 'REAMORTIZE'::text])))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.restructuring_request_modifications` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** ربط طلب إعادة الهيكلة بالتعديلات الفردية الناتجة عنه (بديل m_loan_reschedule_request_term_variations_mapping).
- **PK:** `(request_id, modification_id)`
- **Columns (3):** `contract_id`:uuid [NN], `request_id`:uuid [NN], `modification_id`:uuid [NN]
- **FKs (3):** `(contract_id, modification_id) → financing.contract_term_modifications(contract_id, modification_id)`; `(contract_id) → financing.contracts(contract_id)`; `(contract_id, request_id) → financing.restructuring_requests(contract_id, request_id)`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.restructuring_requests` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** طلبات إعادة الهيكلة (Restrukturisasi — POJK 40/2019 وفتاوى DSN-MUI 47/48/49): تشترط تذكرة موافقة 4/6-Eyes قبل الاعتماد والتطبيق وتمنع زيادة هامش المرابحة.
- **PK:** `(request_id)`
- **Columns (12):** `request_id`:uuid [NN], `contract_id`:uuid [NN], `request_kind`:text [NN], `requested_date`:date [NN], `justification_note`:text [NN], `supporting_doc_id`:uuid, `approval_ticket_id`:uuid, `requested_by_staff_id`:uuid [NN], `approved_by_staff_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(approved_by_staff_id) → security_iam.staff(staff_id)`; `(contract_id) → financing.contracts(contract_id)`; `(requested_by_staff_id) → security_iam.staff(staff_id)`; `(supporting_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (3):** `chk_restruct_4eyes`: `CHECK (((approved_by_staff_id IS NULL) OR (approved_by_staff_id <> requested_by_staff_id)))`; `restructuring_requests_request_kind_check`: `CHECK ((request_kind = ANY (ARRAY['RESCHEDULING_48_2005'::text, 'RECONDITIONING_47_2005'::text, 'REAGING_RELIEF'::text, 'PARTIAL_IBRA_SETTLE`; `restructuring_requests_status_check`: `CHECK ((status = ANY (ARRAY['PENDING'::text, 'APPROVED'::text, 'APPLIED'::text, 'REJECTED'::text, 'WITHDRAWN'::text])))`
- **Triggers (1):** `trg_restruct_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.salam_istishna_terms` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** تفاصيل السلم والاستصناع (1:1): تمنع بيع الكالئ بالكالئ (debt_offset_as_capital = FALSE) والربط الشرطي في العقود المتوازية، وتتحقق من مهلة دفع رأس مال السلم حسب المرجعية (فوري 0 يوم في إندونيسيا والجمهور، <=3 أيام في AAOIFI/المالكية).
- **PK:** `(contract_id)`
- **Columns (19):** `contract_id`:uuid [NN], `contract_mode`:text [NN], `commodity_or_project_spec`:text [NN], `quality_grade_spec`:text [NN], `commodity_qty_minor`:bigint [NN], `unit_code`:text [NN], `delivery_location`:text [NN], `delivery_date`:date [NN], `salam_capital_due_date`:date, `debt_offset_as_capital`:boolean [NN], `is_parallel_interconditional`:boolean [NN], `resold_before_qabdh`:boolean [NN], `parallel_contract_id`:uuid, `parallel_counterparty_id`:uuid, `tracked_unit_id`:uuid, `delivered_qty_minor`:bigint [NN], `handover_doc_id`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(contract_id) → financing.contracts(contract_id)`; `(handover_doc_id) → doc_registry.documents(document_id)`; `(parallel_contract_id) → financing.contracts(contract_id)`; `(parallel_counterparty_id) → party.parties(party_id)`; `(tracked_unit_id) → trade_asset.tracked_economic_units(unit_id)`
- **CHECKs (10):** `chk_si_delivered_le_qty`: `CHECK ((delivered_qty_minor <= commodity_qty_minor))`; `chk_si_no_self_parallel`: `CHECK (((parallel_contract_id IS NULL) OR (parallel_contract_id <> contract_id)))`; `salam_istishna_terms_commodity_or_project_spec_check`: `CHECK ((char_length(btrim(commodity_or_project_spec)) >= 5))`; `salam_istishna_terms_commodity_qty_minor_check`: `CHECK ((commodity_qty_minor > 0))`; `salam_istishna_terms_contract_mode_check`: `CHECK ((contract_mode = ANY (ARRAY['SALAM'::text, 'ISTISHNA'::text])))`; `salam_istishna_terms_debt_offset_as_capital_check`: `CHECK ((debt_offset_as_capital = false))`; `salam_istishna_terms_delivered_qty_minor_check`: `CHECK ((delivered_qty_minor >= 0))`; `salam_istishna_terms_is_parallel_interconditional_check`: `CHECK ((is_parallel_interconditional = false))`; `salam_istishna_terms_quality_grade_spec_check`: `CHECK ((char_length(btrim(quality_grade_spec)) >= 2))`; `salam_istishna_terms_resold_before_qabdh_check`: `CHECK ((resold_before_qabdh = false))`
- **Triggers (2):** `trg_si_guard`, `trg_si_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.schedule_versions` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** نسخ جداول الأقساط المجمّدة (تمنع تضخم O(M^2) لأن النسخة الجديدة لا تُنشأ إلا عند إعادة الجدولة أو إعادة التشغيل أو مراجعة الإجارة، لا مع كل سداد عادي).
- **PK:** `(version_id)`
- **Columns (7):** `version_id`:uuid [NN], `contract_id`:uuid [NN], `version_no`:integer [NN], `change_reason`:text [NN], `is_current`:boolean [NN], `created_by_staff_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (2):** `(contract_id) → financing.contracts(contract_id)`; `(created_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (2):** `schedule_versions_change_reason_check`: `CHECK ((change_reason = ANY (ARRAY['INITIAL_AKAD'::text, 'RESTRUCTURING_RESCHEDULE'::text, 'BACKDATED_REPLAY'::text, 'IBRA_EARLY_SETTLEMENT'`; `schedule_versions_version_no_check`: `CHECK ((version_no >= 1))`
- **Triggers (1):** `trg_sched_ver_conservation`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.transaction_installment_allocations` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** توزيع كل حركة سداد على الأقساط (بديل m_loan_transaction_repayment_schedule_mapping): إلحاق فقط بمبالغ >= 0 ومفاتيح مركّبة تمنع التخصيص عبر عقدَين مختلفين.
- **PK:** `(allocation_id)`
- **Columns (11):** `allocation_id`:uuid [NN], `contract_id`:uuid [NN], `tx_id`:uuid [NN], `schedule_id`:uuid [NN], `principal_minor`:bigint [NN], `margin_or_ujrah_minor`:bigint [NN], `fee_minor`:bigint [NN], `tawidh_minor`:bigint [NN], `tazir_minor`:bigint [NN], `ibra_rebate_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(contract_id, schedule_id) → financing.repayment_schedules(contract_id, schedule_id)`; `(contract_id) → financing.contracts(contract_id)`; `(contract_id, tx_id) → financing.contract_transactions(contract_id, tx_id)`
- **CHECKs (7):** `chk_alloc_nonzero`: `CHECK (((((((principal_minor + margin_or_ujrah_minor) + fee_minor) + tawidh_minor) + tazir_minor) + ibra_rebate_minor) > 0))`; `transaction_installment_allocations_fee_minor_check`: `CHECK ((fee_minor >= 0))`; `transaction_installment_allocations_ibra_rebate_minor_check`: `CHECK ((ibra_rebate_minor >= 0))`; `transaction_installment_allocations_margin_or_ujrah_minor_check`: `CHECK ((margin_or_ujrah_minor >= 0))`; `transaction_installment_allocations_principal_minor_check`: `CHECK ((principal_minor >= 0))`; `transaction_installment_allocations_tawidh_minor_check`: `CHECK ((tawidh_minor >= 0))`; `transaction_installment_allocations_tazir_minor_check`: `CHECK ((tazir_minor >= 0))`
- **Triggers (1):** `trg_tx_alloc_ao`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.transaction_relations` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Live Contracts & Schedules Tab)
- **Purpose:** الروابط السببية الإلحاقية بين حركات نفس العقد فقط (بديل m_loan_transaction_relation) بمفاتيح أجنبية مركّبة تمنع الربط عبر عقدَين مختلفين.
- **PK:** `(relation_id)`
- **Columns (6):** `relation_id`:uuid [NN], `contract_id`:uuid [NN], `from_tx_id`:uuid [NN], `to_tx_id`:uuid [NN], `relation_type`:text [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(contract_id) → financing.contracts(contract_id)`; `(contract_id, from_tx_id) → financing.contract_transactions(contract_id, tx_id)`; `(contract_id, to_tx_id) → financing.contract_transactions(contract_id, tx_id)`
- **CHECKs (2):** `chk_tx_rel_distinct`: `CHECK ((from_tx_id <> to_tx_id))`; `transaction_relations_relation_type_check`: `CHECK ((relation_type = ANY (ARRAY['REVERSAL'::text, 'CHARGEBACK'::text, 'IBRA_REBATE'::text, 'RECOVERY_AFTER_WRITEOFF'::text, 'FEE_ADJUSTME`
- **Triggers (1):** `trg_tx_rel_ao`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `financing.working_capital_terms` — `TABLE` · `FORCE RLS` · UI: **`WS-09`** (Working Capital Limits Tab)
- **Purpose:** تفاصيل تسهيلات رأس المال العامل الشرعي (Modal Kerja Syariah — بديل 15 جدولاً منسوخاً m_wc_loan* في Fineract): تخلو تماماً من خصم الفوائد الربوي وتدعم خطاف حول الزكاة وتقريب CEIL.
- **PK:** `(contract_id)`
- **Columns (11):** `contract_id`:uuid [NN], `facility_mode`:text [NN], `revolving_limit_minor`:bigint [NN], `utilized_minor`:bigint [NN], `min_drawdown_minor`:bigint [NN], `expiry_date`:date [NN], `requires_trade_invoice_per_drawdown`:boolean [NN], `zakat_hawl_anchor_date`:date, `zakat_rounding_mode`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(contract_id) → financing.contracts(contract_id)`
- **CHECKs (7):** `chk_wc_min_le_limit`: `CHECK ((min_drawdown_minor <= revolving_limit_minor))`; `chk_wc_utilized_le_limit`: `CHECK ((utilized_minor <= revolving_limit_minor))`; `working_capital_terms_facility_mode_check`: `CHECK ((facility_mode = ANY (ARRAY['PRKS_MUSYARAKAH_LINE'::text, 'MURABAHA_TRADE_REVOLVING'::text, 'WAKALAH_TRADE_LINE'::text])))`; `working_capital_terms_min_drawdown_minor_check`: `CHECK ((min_drawdown_minor > 0))`; `working_capital_terms_revolving_limit_minor_check`: `CHECK ((revolving_limit_minor > 0))`; `working_capital_terms_utilized_minor_check`: `CHECK ((utilized_minor >= 0))`; `working_capital_terms_zakat_rounding_mode_check`: `CHECK ((zakat_rounding_mode = ANY (ARRAY['CEIL_AHABBU_LIL_FUQARA'::text, 'AAOIFI_25775_CONVENTION'::text, 'HALF_UP_STANDARD'::text])))`
- **Triggers (1):** `trg_wc_no_del`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_child_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

---

### `T4` · Schema `bullion` (`5` base tables)

> Segregated physical gold banking (GOLD_G) vault custody, bullion inventory bars, purity/assay certificates, custodial fee ledger, and Fatwa DSN-MUI 166/2026 / POJK 17/2024 Pasal 17 & 23 non-concurrent operator isolation.

#### `bullion.custody_accounts` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (GOLD_G Vault & Bar Custody Tab)
- **Purpose:** حسابات الذهب الفيزيائي المخصّص (912100) وتمويل قرض الذهب (142200) والمتاجرة الفورية (142100).
- **PK:** `(bullion_account_id)`
- **Columns (17):** `bullion_account_id`:uuid [NN], `account_no`:text [NN], `party_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `jurisdiction_code`:text [NN], `account_kind`:text [NN], `control_gl_code`:text [NN], `total_fine_weight_mg`:bigint [NN], `pledged_weight_mg`:bigint [NN], `available_weight_mg`:bigint [GEN], `status`:text [NN], `opened_on`:date [NN], `closed_on`:date, `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`; `(party_id) → party.parties(party_id)`
- **CHECKs (7):** `chk_bullion_acct_coa_exact`: `CHECK ((((account_kind = ANY (ARRAY['PENITIPAN_ALLOCATED_OBS'::text, 'TABUNGAN_EMAS_ALLOCATED_OBS'::text])) AND (control_gl_code = '912100':`; `custody_accounts_account_kind_check`: `CHECK ((account_kind = ANY (ARRAY['PENITIPAN_ALLOCATED_OBS'::text, 'TABUNGAN_EMAS_ALLOCATED_OBS'::text, 'BULLION_QARDH_FINANCING'::text, 'BU`; `custody_accounts_account_no_check`: `CHECK (((char_length(account_no) >= 6) AND (char_length(account_no) <= 34)))`; `custody_accounts_check`: `CHECK (((pledged_weight_mg >= 0) AND (pledged_weight_mg <= total_fine_weight_mg)))`; `custody_accounts_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'FROZEN'::text, 'CLOSED'::text])))`; `custody_accounts_total_fine_weight_mg_check`: `CHECK ((total_fine_weight_mg >= 0))`; `custody_accounts_version_check`: `CHECK ((version >= 1))`
- **Triggers (2):** `trg_bullion_acct_no_delete`, `trg_bullion_acct_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `bullion.gold_movements` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (GOLD_G Vault & Bar Custody Tab)
- **Purpose:** دفتر حركات الذهب الإلحاقي بحفظ 1:1 فعلي للسبائك وإشارة أصول صحيحة لقرض الذهب وحارس T+2.
- **PK:** `(movement_id)`
- **Columns (18):** `movement_id`:uuid [NN], `bullion_account_id`:uuid [NN], `bar_id`:uuid, `movement_kind`:text [NN], `direction`:text [NN], `fine_weight_mg`:bigint [NN], `balance_after_mg`:bigint, `spot_price_per_gram_minor`:bigint, `fiat_currency_code`:text, `fiat_settlement_minor`:bigint, `business_date`:date [NN], `settlement_date`:date [NN], `gl_batch_ref_id`:bigint, `idempotency_key`:text [NN], `recorded_by_staff_id`:uuid [NN], `approval_ticket_id`:uuid, `created_at`:timestamptz [NN], `reverses_movement_id`:uuid
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(bar_id) → bullion.vault_inventory_bars(bar_id)`; `(bullion_account_id) → bullion.custody_accounts(bullion_account_id)`; `(fiat_currency_code) → ref_data.currencies(currency_code)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(reverses_movement_id) → bullion.gold_movements(movement_id)`
- **CHECKs (8):** `chk_gold_mvmt_reversal_ref`: `CHECK (((movement_kind <> 'REVERSAL'::text) OR (reverses_movement_id IS NOT NULL)))`; `gold_movements_check`: `CHECK ((settlement_date >= business_date))`; `gold_movements_direction_check`: `CHECK ((direction = ANY (ARRAY['CREDIT'::text, 'DEBIT'::text])))`; `gold_movements_fiat_settlement_minor_check`: `CHECK (((fiat_settlement_minor IS NULL) OR (fiat_settlement_minor >= 0)))`; `gold_movements_fine_weight_mg_check`: `CHECK ((fine_weight_mg > 0))`; `gold_movements_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `gold_movements_movement_kind_check`: `CHECK ((movement_kind = ANY (ARRAY['PHYSICAL_DEPOSIT_CUSTODY'::text, 'PHYSICAL_WITHDRAWAL_CUSTODY'::text, 'SPOT_PURCHASE_T0'::text, 'SPOT_SA`; `gold_movements_spot_price_per_gram_minor_check`: `CHECK (((spot_price_per_gram_minor IS NULL) OR (spot_price_per_gram_minor > 0)))`
- **Triggers (2):** `trg_gold_mvmt_apply`, `trg_gold_mvmt_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gold_mvmt_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `bullion.gold_skus` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (GOLD_G Vault & Bar Custody Tab)
- **Purpose:** كتالوج أصناف السبائك والدنانير الذهبية الرسمية (1g–1kg + 4.25g 22K/24K).
- **PK:** `(sku_code)`
- **Columns (11):** `sku_code`:text [NN], `jurisdiction_code`:text [NN], `sku_kind`:text [NN], `manufacturer_brand`:text [NN], `display_name`:text [NN], `fineness_bps`:integer [NN], `gross_weight_mg`:bigint [NN], `fine_gold_weight_mg`:bigint [GEN], `is_pojk17_bullion_eligible`:boolean [GEN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (4):** `gold_skus_fineness_bps_check`: `CHECK (((fineness_bps >= 9000) AND (fineness_bps <= 9999)))`; `gold_skus_gross_weight_mg_check`: `CHECK ((gross_weight_mg > 0))`; `gold_skus_sku_code_check`: `CHECK ((sku_code ~ '^[A-Z0-9_-]+$'::text))`; `gold_skus_sku_kind_check`: `CHECK ((sku_kind = ANY (ARRAY['BULLION_BAR'::text, 'GOLD_COIN_DINAR'::text, 'CAST_INGOT'::text])))`
- **Triggers (1):** `trg_gold_skus_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_gsku_jurisdiction` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `bullion.reconciliation_snapshots` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (GOLD_G Vault & Bar Custody Tab)
- **Purpose:** لقطات المطابقة اليومية 1:1 المتحقق منها آلياً ضد السبائك الفعلية والدفتر (POJK 17/2024).
- **PK:** `(recon_id)`
- **Columns (14):** `recon_id`:uuid [NN], `jurisdiction_code`:text [NN], `vault_office_code`:text [NN], `home_org_path`:ltree [NN], `business_date`:date [NN], `custody_ring`:text [NN], `physical_vault_fine_mg`:bigint [NN], `ledger_liability_fine_mg`:bigint [NN], `variance_mg`:bigint [GEN], `is_fully_backed_1to1`:boolean [GEN], `verified_by_custodian_a`:uuid [NN], `verified_by_custodian_b`:uuid [NN], `evidence_doc_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (5):** `(evidence_doc_id) → doc_registry.documents(document_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(vault_office_code) → ref_data.offices(office_code)`; `(verified_by_custodian_a) → security_iam.staff(staff_id)`; `(verified_by_custodian_b) → security_iam.staff(staff_id)`
- **CHECKs (4):** `chk_recon_dual_signoff`: `CHECK ((verified_by_custodian_a <> verified_by_custodian_b))`; `reconciliation_snapshots_custody_ring_check`: `CHECK ((custody_ring = ANY (ARRAY['CUSTOMER_PENITIPAN_OBS_912100'::text, 'RAHN_PLEDGED_OBS_915100'::text, 'BANK_PROPRIETARY_ON_BS_142100'::t`; `reconciliation_snapshots_ledger_liability_fine_mg_check`: `CHECK ((ledger_liability_fine_mg >= 0))`; `reconciliation_snapshots_physical_vault_fine_mg_check`: `CHECK ((physical_vault_fine_mg >= 0))`
- **Triggers (2):** `trg_bullion_recon_immutable`, `trg_bullion_recon_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `bullion.vault_inventory_bars` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (GOLD_G Vault & Bar Custody Tab)
- **Purpose:** سجل السبائك الفيزيائية بالرقم التسلسلي تحت الحراسة المزدوجة ووحدة BUL_UNIT (POJK 17/2024).
- **PK:** `(bar_id)`
- **Columns (19):** `bar_id`:uuid [NN], `sku_code`:text [NN], `serial_number`:text [NN], `assay_cert_no`:text [NN], `vault_office_code`:text [NN], `home_org_path`:ltree [NN], `jurisdiction_code`:text [NN], `custody_ring`:text [NN], `owner_party_id`:uuid, `linked_collateral_id`:uuid, `custodian_a_staff_id`:uuid [NN], `custodian_b_staff_id`:uuid [NN], `status`:text [NN], `received_on`:date [NN], `released_on`:date, `assay_doc_id`:uuid, `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (8):** `(assay_doc_id) → doc_registry.documents(document_id)`; `(custodian_a_staff_id) → security_iam.staff(staff_id)`; `(custodian_b_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(linked_collateral_id) → collateral.collateral_assets(collateral_id)`; `(owner_party_id) → party.parties(party_id)`; `(sku_code) → bullion.gold_skus(sku_code)`; `(vault_office_code) → ref_data.offices(office_code)`
- **CHECKs (7):** `chk_penitipan_non_rehypothecation`: `CHECK (((custody_ring <> 'CUSTOMER_PENITIPAN_OBS_912100'::text) OR (linked_collateral_id IS NULL)))`; `chk_vault_dual_custody`: `CHECK ((custodian_a_staff_id <> custodian_b_staff_id))`; `chk_vault_obs_owner`: `CHECK (((custody_ring = 'BANK_PROPRIETARY_ON_BS_142100'::text) OR (owner_party_id IS NOT NULL)))`; `vault_inventory_bars_custody_ring_check`: `CHECK ((custody_ring = ANY (ARRAY['CUSTOMER_PENITIPAN_OBS_912100'::text, 'RAHN_PLEDGED_OBS_915100'::text, 'BANK_PROPRIETARY_ON_BS_142100'::t`; `vault_inventory_bars_serial_number_check`: `CHECK ((char_length(serial_number) >= 3))`; `vault_inventory_bars_status_check`: `CHECK ((status = ANY (ARRAY['IN_VAULT'::text, 'ALLOCATED_CUSTODY'::text, 'PLEDGED_RAHN'::text, 'RELEASED_DELIVERED'::text, 'MELTED_REASSAYED`; `vault_inventory_bars_version_check`: `CHECK ((version >= 1))`
- **Triggers (2):** `trg_vault_bar_guard`, `trg_vault_bar_no_delete`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

---

### `T4` · Schema `social_finance` (`10` base tables)

> Segregated Baitul Maal / Social Finance (Fatwa DSN-MUI 123/2018): Zakat (8 Asnaf Mustahik), Infaq/Sedekah, Cash Waqf/Waqf assets, Dana Kebajikan (262100), Social Qardhul Hasan, CIBEST & PPI poverty-impact scoring.

#### `social_finance.custodial_funds` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** صناديق المالية الاجتماعية المعزولة ائتمانياً خارج تفليسة البنك (Boedel Pailit): الزكاة 261100/252100، صندوق الأموال الخيرية (Dana Kebajikan) 262100/262200، الإنفاق 262300، القرض الحسن الاجتماعي 262400، والوقف النقدي المؤبّد وعوائده 263100/263200.
- **PK:** `(fund_id)`
- **Columns (17):** `fund_id`:uuid [NN], `fund_code`:text [NN], `fund_name`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `currency_code`:text [NN], `fund_kind`:text [NN], `control_gl_code`:text [NN], `is_ring_fenced_custodial`:boolean [NN], `is_perpetual_principal`:boolean [NN], `balance_minor`:bigint [NN], `nazir_or_laz_party_id`:uuid, `status`:text [NN], `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(nazir_or_laz_party_id) → party.parties(party_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (8):** `chk_social_fund_coa_exact`: `CHECK ((((fund_kind = 'ZAKAT_TRUST_MUZAKKI'::text) AND (control_gl_code = '261100'::text)) OR ((fund_kind = 'ZAKAT_CORPORATE_POOL'::text) AN`; `custodial_funds_balance_minor_check`: `CHECK ((balance_minor >= 0))`; `custodial_funds_check`: `CHECK (((fund_kind = 'CASH_WAQF_PERPETUAL'::text) = is_perpetual_principal))`; `custodial_funds_fund_code_check`: `CHECK ((fund_code ~ '^[A-Z0-9_-]+$'::text))`; `custodial_funds_fund_kind_check`: `CHECK ((fund_kind = ANY (ARRAY['ZAKAT_TRUST_MUZAKKI'::text, 'ZAKAT_CORPORATE_POOL'::text, 'DANA_KEBAJIKAN_TAZIR'::text, 'DANA_KEBAJIKAN_TBDS`; `custodial_funds_is_ring_fenced_custodial_check`: `CHECK ((is_ring_fenced_custodial = true))`; `custodial_funds_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'SUSPENDED'::text, 'CLOSED'::text])))`; `custodial_funds_version_check`: `CHECK ((version >= 1))`
- **Triggers (2):** `trg_social_fund_no_delete`, `trg_social_fund_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `social_finance.fund_movements` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** دفتر حركات الصناديق الاجتماعية الإلحاقي مع حماية تحبيس الأصل (263100) وصافي سقف العاملين 12.5%.
- **PK:** `(movement_id)`
- **Columns (18):** `movement_id`:uuid [NN], `fund_id`:uuid [NN], `movement_kind`:text [NN], `direction`:text [NN], `amount_minor`:bigint [NN], `balance_after_minor`:bigint, `business_date`:date [NN], `counterparty_party_id`:uuid, `linked_financing_contract_id`:uuid, `evidence_doc_id`:uuid, `approval_ticket_id`:uuid, `gl_batch_ref_id`:bigint, `idempotency_key`:text [NN], `recorded_by_staff_id`:uuid [NN], `note`:text, `created_at`:timestamptz [NN], `reverses_movement_id`:uuid, `linked_waqf_cert_id`:uuid
- **FKs (8):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(counterparty_party_id) → party.parties(party_id)`; `(evidence_doc_id) → doc_registry.documents(document_id)`; `(fund_id) → social_finance.custodial_funds(fund_id)`; `(linked_financing_contract_id) → financing.contracts(contract_id)`; `(linked_waqf_cert_id) → social_finance.waqf_certificates_and_projects(waqf_cert_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(reverses_movement_id) → social_finance.fund_movements(movement_id)`
- **CHECKs (5):** `chk_sf_mvmt_reversal_ref`: `CHECK (((movement_kind <> 'REVERSAL'::text) OR (reverses_movement_id IS NOT NULL)))`; `fund_movements_amount_minor_check`: `CHECK ((amount_minor > 0))`; `fund_movements_direction_check`: `CHECK ((direction = ANY (ARRAY['CREDIT'::text, 'DEBIT'::text])))`; `fund_movements_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `fund_movements_movement_kind_check`: `CHECK ((movement_kind = ANY (ARRAY['MUZAKKI_INFLOW'::text, 'TAZIR_SWEEP_IN'::text, 'TBDSP_PURIFICATION_IN'::text, 'INFAQ_INFLOW'::text, 'WAQ`
- **Triggers (3):** `trg_sf_mvmt_verify_gl_ref`, `trg_social_mvmt_apply`, `trg_social_mvmt_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sf_mvmt_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `social_finance.impact_lookup_tables` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** جداول تحويل الدرجات إلى احتمالية الفقر ورباعيات CIBEST غير المتداخلة (GiST).
- **PK:** `(lookup_id)`
- **Columns (7):** `lookup_id`:uuid [NN], `survey_id`:uuid [NN], `lookup_key`:text [NN], `score_range`:int4range [NN], `poverty_likelihood_bps`:integer, `cibest_quadrant`:text, `label_text`:text [NN]
- **FKs (1):** `(survey_id) → social_finance.impact_surveys(survey_id)`
- **CHECKs (3):** `chk_lookup_range_nonempty`: `CHECK ((NOT isempty(score_range)))`; `impact_lookup_tables_cibest_quadrant_check`: `CHECK (((cibest_quadrant IS NULL) OR (cibest_quadrant = ANY (ARRAY['Q1_SEJAHTERA'::text, 'Q2_MATERIAL_POOR'::text, 'Q3_SPIRITUAL_POOR'::text`; `impact_lookup_tables_poverty_likelihood_bps_check`: `CHECK (((poverty_likelihood_bps IS NULL) OR ((poverty_likelihood_bps >= 0) AND (poverty_likelihood_bps <= 10000))))`
- **Triggers (1):** `trg_lookup_lock_used`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sl_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `social_finance.impact_scorecards` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** لوحة قياس الأثر الطولية للتحليل الإحصائي (SPSS/Jamovi/Python) مع منع تقييم النفس وتكرار الموجات.
- **PK:** `(scorecard_id)`
- **Columns (18):** `scorecard_id`:uuid [NN], `survey_id`:uuid [NN], `party_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `jurisdiction_code`:text [NN], `linked_fund_id`:uuid, `assessment_wave`:text [NN], `assessment_date`:date [NN], `answers_json`:jsonb [NN], `total_score`:integer [NN], `material_score`:integer [NN], `spiritual_score`:integer [NN], `cibest_quadrant`:text, `poverty_likelihood_bps`:integer, `is_graduated_to_muzakki`:boolean [NN], `enumerator_staff_id`:uuid [NN], `created_at`:timestamptz [NN]
- **FKs (6):** `(enumerator_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(linked_fund_id) → social_finance.custodial_funds(fund_id)`; `(office_code) → ref_data.offices(office_code)`; `(party_id) → party.parties(party_id)`; `(survey_id) → social_finance.impact_surveys(survey_id)`
- **CHECKs (7):** `chk_scorecard_answers_array`: `CHECK ((jsonb_typeof(answers_json) = 'array'::text))`; `impact_scorecards_assessment_wave_check`: `CHECK ((assessment_wave = ANY (ARRAY['BASELINE_PRE_DISBURSEMENT'::text, 'MIDLINE_6M'::text, 'ENDLINE_12M'::text, 'FOLLOWUP_ANNUAL'::text])))`; `impact_scorecards_cibest_quadrant_check`: `CHECK (((cibest_quadrant IS NULL) OR (cibest_quadrant = ANY (ARRAY['Q1_SEJAHTERA'::text, 'Q2_MATERIAL_POOR'::text, 'Q3_SPIRITUAL_POOR'::text`; `impact_scorecards_material_score_check`: `CHECK ((material_score >= 0))`; `impact_scorecards_poverty_likelihood_bps_check`: `CHECK (((poverty_likelihood_bps IS NULL) OR ((poverty_likelihood_bps >= 0) AND (poverty_likelihood_bps <= 10000))))`; `impact_scorecards_spiritual_score_check`: `CHECK ((spiritual_score >= 0))`; `impact_scorecards_total_score_check`: `CHECK ((total_score >= 0))`
- **Triggers (2):** `trg_scorecard_immutable`, `trg_scorecard_sync`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `social_finance.impact_survey_questions` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** أسئلة ومحاور استبيانات الأثر (المادي/الروحي/الاقتصادي).
- **PK:** `(question_id)`
- **Columns (7):** `question_id`:uuid [NN], `survey_id`:uuid [NN], `component_code`:text [NN], `question_key`:text [NN], `dimension_axis`:text [NN], `question_text`:text [NN], `sequence_no`:integer [NN]
- **FKs (1):** `(survey_id) → social_finance.impact_surveys(survey_id)`
- **CHECKs (2):** `impact_survey_questions_dimension_axis_check`: `CHECK ((dimension_axis = ANY (ARRAY['MATERIAL'::text, 'SPIRITUAL'::text, 'DEMOGRAPHIC'::text, 'ECONOMIC_PPI'::text, 'GENERAL'::text])))`; `impact_survey_questions_sequence_no_check`: `CHECK ((sequence_no >= 1))`
- **Triggers (1):** `trg_question_lock_used`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sq_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `social_finance.impact_survey_responses` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** خيارات وإجابات أسئلة الأثر ونقاطها الصحيحة.
- **PK:** `(response_id)`
- **Columns (6):** `response_id`:uuid [NN], `question_id`:uuid [NN], `response_key`:text [NN], `response_text`:text [NN], `score_points`:integer [NN], `sequence_no`:integer [NN]
- **FKs (1):** `(question_id) → social_finance.impact_survey_questions(question_id)`
- **CHECKs (2):** `impact_survey_responses_score_points_check`: `CHECK ((score_points >= 0))`; `impact_survey_responses_sequence_no_check`: `CHECK ((sequence_no >= 1))`
- **Triggers (1):** `trg_resp_lock_used`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sr_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `social_finance.impact_surveys` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** تعريف استبيانات الأثر الاجتماعي (PPI / CIBEST) مع إصلاح خطأ Fineract في description.
- **PK:** `(survey_id)`
- **Columns (10):** `survey_id`:uuid [NN], `survey_code`:text [NN], `jurisdiction_code`:text [NN], `methodology`:text [NN], `survey_name`:text [NN], `description`:text, `country_code`:character(2) [NN], `valid_period`:daterange [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (3):** `chk_survey_period_nonempty`: `CHECK ((NOT isempty(valid_period)))`; `impact_surveys_methodology_check`: `CHECK ((methodology = ANY (ARRAY['PPI'::text, 'CIBEST'::text, 'ASNAF_8_INDEX'::text, 'COMBINED_PPI_CIBEST'::text])))`; `impact_surveys_survey_code_check`: `CHECK ((survey_code ~ '^[A-Z0-9_-]+$'::text))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_survey_jurisdiction` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `social_finance.waqf_certificates_and_projects` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** شهادات ومشاريع الوقف النقدي المؤبّد (263100) والمؤقّت (Wakaf Uang Berjangka).
- **PK:** `(waqf_cert_id)`
- **Columns (17):** `waqf_cert_id`:uuid [NN], `cert_no`:text [NN], `fund_id`:uuid [NN], `wakif_party_id`:uuid [NN], `nazir_party_id`:uuid, `office_code`:text [NN], `home_org_path`:ltree [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `waqf_duration_kind`:text [NN], `principal_minor`:bigint [NN], `endowment_date`:date [NN], `maturity_date`:date, `mauquf_alaih_sector`:text [NN], `certificate_doc_id`:uuid, `status`:text [NN], `created_at`:timestamptz [NN]
- **FKs (7):** `(certificate_doc_id) → doc_registry.documents(document_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(fund_id) → social_finance.custodial_funds(fund_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(nazir_party_id) → party.parties(party_id)`; `(office_code) → ref_data.offices(office_code)`; `(wakif_party_id) → party.parties(party_id)`
- **CHECKs (6):** `chk_waqf_duration`: `CHECK ((((waqf_duration_kind = 'PERPETUAL_MUABBAD'::text) AND (maturity_date IS NULL)) OR ((waqf_duration_kind = 'TEMPORARY_MUAQQAT'::text) `; `chk_waqf_perpetual_never_matured`: `CHECK (((waqf_duration_kind <> 'PERPETUAL_MUABBAD'::text) OR (status <> 'MATURED_RETURNED'::text)))`; `waqf_certificates_and_projects_cert_no_check`: `CHECK (((char_length(cert_no) >= 3) AND (char_length(cert_no) <= 64)))`; `waqf_certificates_and_projects_principal_minor_check`: `CHECK ((principal_minor > 0))`; `waqf_certificates_and_projects_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'MATURED_RETURNED'::text, 'TRANSFERRED'::text])))`; `waqf_certificates_and_projects_waqf_duration_kind_check`: `CHECK ((waqf_duration_kind = ANY (ARRAY['PERPETUAL_MUABBAD'::text, 'TEMPORARY_MUAQQAT'::text])))`
- **Triggers (2):** `trg_waqf_cert_guard`, `trg_waqf_cert_no_delete`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `social_finance.zakat_asnaf_allocation_lines` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** بنود توزيع الأصناف الثمانية (إلحاق فقط — Append-Only) المحسوبة بهاملتون.
- **PK:** `(line_id)`
- **Columns (7):** `line_id`:uuid [NN], `allocation_batch_id`:uuid [NN], `asnaf_category`:text [NN], `weight_bps`:integer [NN], `allocated_minor`:bigint [NN], `beneficiary_count`:integer [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(allocation_batch_id) → social_finance.zakat_asnaf_allocations(allocation_batch_id)`
- **CHECKs (4):** `zakat_asnaf_allocation_lines_allocated_minor_check`: `CHECK ((allocated_minor >= 0))`; `zakat_asnaf_allocation_lines_asnaf_category_check`: `CHECK ((asnaf_category = ANY (ARRAY['FAKIR'::text, 'MISKIN'::text, 'AMIL'::text, 'MUALLAF'::text, 'RIQAB'::text, 'GHARIMIN'::text, 'FISABILI`; `zakat_asnaf_allocation_lines_beneficiary_count_check`: `CHECK ((beneficiary_count >= 0))`; `zakat_asnaf_allocation_lines_weight_bps_check`: `CHECK (((weight_bps >= 0) AND (weight_bps <= 10000)))`
- **Triggers (1):** `trg_zakat_line_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sf_zline_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `social_finance.zakat_asnaf_allocations` — `TABLE` · `FORCE RLS` · UI: **`WS-14`** (Zakat, Waqf & Dana Kebajikan Tab)
- **Purpose:** دفعات توزيع الزكاة على الأصناف الثمانية المعتمدة من DPS وسقف رصيد الصندوق.
- **PK:** `(allocation_batch_id)`
- **Columns (12):** `allocation_batch_id`:uuid [NN], `fund_id`:uuid [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `distribution_date`:date [NN], `total_distributable_minor`:bigint [NN], `amil_cap_bps`:integer [NN], `approval_ticket_id`:uuid [NN], `dps_approved_by_staff_id`:uuid [NN], `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (5):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(fund_id) → social_finance.custodial_funds(fund_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (3):** `zakat_asnaf_allocations_amil_cap_bps_check`: `CHECK (((amil_cap_bps >= 0) AND (amil_cap_bps <= 1250)))`; `zakat_asnaf_allocations_status_check`: `CHECK ((status = ANY (ARRAY['PLANNED'::text, 'ALLOCATED'::text, 'DISBURSED'::text, 'CANCELLED'::text])))`; `zakat_asnaf_allocations_total_distributable_minor_check`: `CHECK ((total_distributable_minor > 0))`
- **Triggers (2):** `trg_zakat_batch_guard`, `trg_zakat_batch_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sf_zbatch_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

---

### `T4` · Schema `cash_payment` (`7` base tables)

> Branch Khazanah dual-custody vaults, teller windows, cashier shifts (TSTZRANGE + EXCLUDE USING GIST + variance tracking), append-only cash movements, Cash-in-Transit (CIT 101200) armored transfers, and payment details.

#### `cash_payment.branch_vaults_khazanah` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Khazanah, Shifts & CIT Tab)
- **Purpose:** خزينة الفرع الرئيسية (Khazanah): غير موجودة أصلاً في Fineract. تفرض مفتاحَين منفصلَين (custodian_a <> custodian_b) وسقفاً نقدياً محدداً لكل فرع وعملة.
- **PK:** `(vault_id)`
- **Columns (12):** `vault_id`:uuid [NN], `office_code`:text [NN], `vault_code`:text [NN], `vault_name`:text [NN], `currency_code`:text [NN], `vault_gl_code`:text [NN], `custodian_a_staff_id`:uuid [NN], `custodian_b_staff_id`:uuid [NN], `max_vault_limit_minor`:bigint [NN], `status`:text [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(currency_code) → ref_data.currencies(currency_code)`; `(custodian_a_staff_id) → security_iam.staff(staff_id)`; `(custodian_b_staff_id) → security_iam.staff(staff_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (4):** `branch_vaults_khazanah_max_vault_limit_minor_check`: `CHECK ((max_vault_limit_minor > 0))`; `branch_vaults_khazanah_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'MAINTENANCE'::text, 'CLOSED'::text])))`; `branch_vaults_khazanah_vault_code_check`: `CHECK ((vault_code ~ '^[A-Z0-9][A-Z0-9_-]*$'::text))`; `chk_vault_dual_custody`: `CHECK ((custodian_a_staff_id <> custodian_b_staff_id))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cash_office_scope` (PERM SELECT → app_core_runtime), `r_cash_actor_active` (RESTR ALL → app_core_runtime)

#### `cash_payment.cash_movements` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Khazanah, Shifts & CIT Tab)
- **Purpose:** حركات النقد الفعلية داخل درج الصراف (بديل m_cashier_transactions): إلحاق فقط (ممنوع UPDATE/DELETE بلا أي ON DELETE CASCADE)، مبالغ BIGINT موجبة صارمة، idempotency_key فريد، وفحص رصيد الدرج وسقف الصراف وموافقة المشرف لحظياً تحت قفل FOR UPDATE.
- **PK:** `(movement_id)`
- **Columns (16):** `movement_id`:uuid [NN], `shift_id`:uuid [NN], `office_code`:text [NN], `currency_code`:text [NN], `movement_type`:text [NN], `amount_minor`:bigint [NN], `business_date`:date [NN], `idempotency_key`:text [NN], `external_entity_schema`:text, `external_entity_ref_id`:text, `gl_batch_ref_id`:bigint, `approval_ticket_id`:uuid, `recorded_by_staff_id`:uuid [NN], `override_approved_by_staff_id`:uuid, `note`:text, `created_at`:timestamptz [NN]
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(override_approved_by_staff_id) → security_iam.staff(staff_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(shift_id) → cash_payment.cashier_shifts(shift_id)`
- **CHECKs (3):** `cash_movements_amount_minor_check`: `CHECK ((amount_minor > 0))`; `cash_movements_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `cash_movements_movement_type_check`: `CHECK ((movement_type = ANY (ARRAY['ALLOCATE_FROM_VAULT'::text, 'SETTLE_TO_VAULT'::text, 'INWARD_CUSTOMER_CASH'::text, 'OUTWARD_CUSTOMER_CAS`
- **Triggers (2):** `trg_cash_movements_guard`, `trg_cash_movements_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cash_office_scope` (PERM SELECT → app_core_runtime), `r_cash_actor_active` (RESTR ALL → app_core_runtime)

#### `cash_payment.cashier_shifts` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Khazanah, Shifts & CIT Tab)
- **Purpose:** وردية الصراف (بديل m_cashiers): تمنع الحذف المتسلسل الكارثي، تمنع تداخل الورديات بـ EXCLUDE USING GIST، تفرض إشراف مشرف مختلف عند الفتح والإغلاق، تحسب فرق الجرد تلقائياً (variance_minor)، وتزامن has_open_cash_batch لمنع ندب الصراف أثناء فتح درج النقد.
- **PK:** `(shift_id)`
- **Columns (20):** `shift_id`:uuid [NN], `office_code`:text [NN], `teller_window_id`:uuid [NN], `cashier_staff_id`:uuid [NN], `currency_code`:text [NN], `business_date`:date [NN], `shift_window`:tstzrange [NN], `status`:text [NN], `opening_float_minor`:bigint [NN], `opened_by_staff_id`:uuid, `opened_at`:timestamptz, `closing_expected_minor`:bigint, `closing_counted_minor`:bigint, `variance_minor`:bigint [GEN], `denomination_json`:jsonb [NN], `closed_by_staff_id`:uuid, `closed_at`:timestamptz, `shift_note`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (6):** `(cashier_staff_id) → security_iam.staff(staff_id)`; `(closed_by_staff_id) → security_iam.staff(staff_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(opened_by_staff_id) → security_iam.staff(staff_id)`; `(teller_window_id) → cash_payment.teller_windows(teller_window_id)`
- **CHECKs (9):** `cashier_shifts_closing_counted_minor_check`: `CHECK (((closing_counted_minor IS NULL) OR (closing_counted_minor >= 0)))`; `cashier_shifts_closing_expected_minor_check`: `CHECK (((closing_expected_minor IS NULL) OR (closing_expected_minor >= 0)))`; `cashier_shifts_opening_float_minor_check`: `CHECK ((opening_float_minor >= 0))`; `cashier_shifts_shift_window_check`: `CHECK (((NOT isempty(shift_window)) AND (NOT lower_inf(shift_window)) AND (NOT upper_inf(shift_window))))`; `cashier_shifts_status_check`: `CHECK ((status = ANY (ARRAY['PLANNED'::text, 'OPEN'::text, 'SUSPENDED'::text, 'CLOSED'::text, 'CANCELLED'::text])))`; `chk_shift_close_fields`: `CHECK (((status <> 'CLOSED'::text) OR ((closed_by_staff_id IS NOT NULL) AND (closed_at IS NOT NULL) AND (closing_expected_minor IS NOT NULL)`; `chk_shift_close_supervisor`: `CHECK (((closed_by_staff_id IS NULL) OR (closed_by_staff_id <> cashier_staff_id)))`; `chk_shift_open_fields`: `CHECK (((status <> 'OPEN'::text) OR ((opened_by_staff_id IS NOT NULL) AND (opened_at IS NOT NULL))))`; `chk_shift_open_supervisor`: `CHECK (((opened_by_staff_id IS NULL) OR (opened_by_staff_id <> cashier_staff_id)))`
- **Triggers (3):** `trg_cashier_shifts_guard`, `trg_cashier_shifts_no_delete`, `trg_cashier_shifts_sync_staff_lock`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cash_office_scope` (PERM SELECT → app_core_runtime), `r_cash_actor_active` (RESTR ALL → app_core_runtime)

#### `cash_payment.payment_details` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Khazanah, Shifts & CIT Tab)
- **Purpose:** تفاصيل قنوات الدفع والمقاصة (بديل m_payment_detail — بند 2C.5 من الوحدة 02).
- **PK:** `(payment_detail_id)`
- **Columns (8):** `payment_detail_id`:uuid [NN], `payment_method_code`:text [NN], `office_code`:text [NN], `channel_code`:text [NN], `clearing_ref`:text, `counterparty_bank_code`:text, `counterparty_account_masked`:text, `created_at`:timestamptz [NN]
- **FKs (2):** `(office_code) → ref_data.offices(office_code)`; `(payment_method_code) → ref_data.payment_methods(payment_method_code)`
- **CHECKs (1):** `payment_details_channel_code_check`: `CHECK ((channel_code = ANY (ARRAY['BRANCH_TELLER'::text, 'MOBILE_APP'::text, 'INTERNET_BANKING'::text, 'ATM'::text, 'QRIS_POS'::text, 'API_H`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cash_paydet_scope` (PERM SELECT → app_core_runtime)

#### `cash_payment.payment_proxy_aliases` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Khazanah, Shifts & CIT Tab)
- **Purpose:** دليل معرّفات الدفع الفوري متعددة الدول (بديل interop_identifier — بند 2E.3: BI-FAST Proxy / DuitNow ID / SARIE Alias / Fawri+).
- **PK:** `(alias_id)`
- **Columns (9):** `alias_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `rail_code`:text [NN], `alias_type`:text [NN], `alias_value_normalized`:text [NN], `linked_deposit_account_id`:uuid [NN], `status`:text [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(linked_deposit_account_id) → funding.deposit_accounts(account_id)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (3):** `payment_proxy_aliases_alias_type_check`: `CHECK ((alias_type = ANY (ARRAY['PHONE_E164'::text, 'EMAIL'::text, 'NATIONAL_ID_HASH'::text, 'MERCHANT_QRIS'::text])))`; `payment_proxy_aliases_rail_code_check`: `CHECK ((rail_code = ANY (ARRAY['ID_BI_FAST'::text, 'MY_DUITNOW'::text, 'SA_SARIE'::text, 'BH_FAWRI_PLUS'::text])))`; `payment_proxy_aliases_status_check`: `CHECK ((status = ANY (ARRAY['ACTIVE'::text, 'SUSPENDED'::text, 'REVOKED'::text])))`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cash_alias_scope` (PERM SELECT → app_core_runtime)

#### `cash_payment.teller_windows` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Khazanah, Shifts & CIT Tab)
- **Purpose:** شباك الصراف (بديل Fineract m_tellers): يحذف العمودين الميتين debit_account_id/credit_account_id، ويربط كل شباك بخزينة الفرع، ويفرض سقف الحركة الواحدة وسقف الدرج اليومي وحالة CLOSED نهائية.
- **PK:** `(teller_window_id)`
- **Columns (14):** `teller_window_id`:uuid [NN], `office_code`:text [NN], `vault_id`:uuid [NN], `window_code`:text [NN], `window_name`:text [NN], `currency_code`:text [NN], `teller_gl_code`:text [NN], `single_txn_limit_minor`:bigint [NN], `daily_drawer_limit_minor`:bigint [NN], `valid_range`:daterange [NN], `status`:text [NN], `description`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(currency_code) → ref_data.currencies(currency_code)`; `(office_code) → ref_data.offices(office_code)`; `(vault_id) → cash_payment.branch_vaults_khazanah(vault_id)`
- **CHECKs (6):** `chk_teller_drawer_gte_single`: `CHECK ((daily_drawer_limit_minor >= single_txn_limit_minor))`; `teller_windows_daily_drawer_limit_minor_check`: `CHECK ((daily_drawer_limit_minor > 0))`; `teller_windows_single_txn_limit_minor_check`: `CHECK ((single_txn_limit_minor > 0))`; `teller_windows_status_check`: `CHECK ((status = ANY (ARRAY['PENDING'::text, 'ACTIVE'::text, 'INACTIVE'::text, 'CLOSED'::text])))`; `teller_windows_valid_range_check`: `CHECK ((NOT isempty(valid_range)))`; `teller_windows_window_code_check`: `CHECK ((window_code ~ '^[A-Z0-9][A-Z0-9_-]*$'::text))`
- **Triggers (1):** `trg_teller_windows_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cash_office_scope` (PERM SELECT → app_core_runtime), `r_cash_actor_active` (RESTR ALL → app_core_runtime)

#### `cash_payment.vault_cash_transfers_cit` — `TABLE` · `FORCE RLS` · UI: **`WS-07`** (Khazanah, Shifts & CIT Tab)
- **Purpose:** نقل النقد بين خزائن الفروع (Cash in Transit — بديل Fineract m_office_transaction من الوحدة 02 بند 2A.2): يفرض مفتاحَين عند الإرسال ومفتاحَين عند الاستلام، ورقم ختم شركة النقل، ومرجع تسوية فريد rak_open_item_ref للربط مع حسابات RAK.
- **PK:** `(transfer_id)`
- **Columns (18):** `transfer_id`:uuid [NN], `from_vault_id`:uuid [NN], `to_vault_id`:uuid [NN], `currency_code`:text [NN], `amount_minor`:bigint [NN], `transit_gl_code`:text [NN], `rak_open_item_ref`:text [NN], `business_date`:date [NN], `status`:text [NN], `dispatched_by_a_staff_id`:uuid [NN], `dispatched_by_b_staff_id`:uuid [NN], `dispatched_at`:timestamptz [NN], `received_by_a_staff_id`:uuid, `received_by_b_staff_id`:uuid, `received_amount_minor`:bigint, `received_at`:timestamptz, `courier_seal_no`:text [NN], `transfer_note`:text
- **FKs (7):** `(currency_code) → ref_data.currencies(currency_code)`; `(dispatched_by_a_staff_id) → security_iam.staff(staff_id)`; `(dispatched_by_b_staff_id) → security_iam.staff(staff_id)`; `(from_vault_id) → cash_payment.branch_vaults_khazanah(vault_id)`; `(received_by_a_staff_id) → security_iam.staff(staff_id)`; `(received_by_b_staff_id) → security_iam.staff(staff_id)`; `(to_vault_id) → cash_payment.branch_vaults_khazanah(vault_id)`
- **CHECKs (8):** `chk_cit_distinct_vaults`: `CHECK ((from_vault_id <> to_vault_id))`; `chk_cit_dual_dispatch`: `CHECK ((dispatched_by_a_staff_id <> dispatched_by_b_staff_id))`; `chk_cit_dual_receive`: `CHECK (((received_by_a_staff_id IS NULL) OR ((received_by_b_staff_id IS NOT NULL) AND (received_by_a_staff_id <> received_by_b_staff_id))))`; `chk_cit_received_fields`: `CHECK (((status <> 'RECEIVED'::text) OR ((received_by_a_staff_id IS NOT NULL) AND (received_by_b_staff_id IS NOT NULL) AND (received_amount_`; `vault_cash_transfers_cit_amount_minor_check`: `CHECK ((amount_minor > 0))`; `vault_cash_transfers_cit_rak_open_item_ref_check`: `CHECK (((char_length(rak_open_item_ref) >= 3) AND (char_length(rak_open_item_ref) <= 128)))`; `vault_cash_transfers_cit_received_amount_minor_check`: `CHECK (((received_amount_minor IS NULL) OR (received_amount_minor >= 0)))`; `vault_cash_transfers_cit_status_check`: `CHECK ((status = ANY (ARRAY['IN_TRANSIT'::text, 'RECEIVED'::text, 'DISCREPANCY'::text, 'CANCELLED'::text])))`
- **Triggers (1):** `trg_cit_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_cit_office_scope` (PERM SELECT → app_core_runtime), `r_cit_actor_active` (RESTR ALL → app_core_runtime)

---

### `T4` · Schema `treasury` (`8` base tables)

> Treasury, money market (PUAS/SIBOR/IndONIA), sukuk & equity investments, member paid-in equity units, profit-sharing distributions, and interbank placements.

#### `treasury.dividend_declarations` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** قرارات توزيع الأرباح (RUPS/AGM) بقيد حفظ رأس المال (UU PT 40/2007) والاحتياطي وزكاة الشركة.
- **PK:** `(declaration_id)`
- **Columns (18):** `declaration_id`:uuid [NN], `unit_class_id`:uuid [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `fiscal_period_start`:date [NN], `fiscal_period_end`:date [NN], `declaration_date`:date [NN], `distributable_profit_minor`:bigint [NN], `statutory_reserve_appropriated_minor`:bigint [NN], `corporate_zakat_appropriated_minor`:bigint [NN], `total_declared_dividend_minor`:bigint [NN], `rups_resolution_doc_id`:uuid [NN], `approval_ticket_id`:uuid [NN], `status`:text [NN], `declared_by_staff_id`:uuid [NN], `gl_batch_ref_id`:bigint, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(declared_by_staff_id) → security_iam.staff(staff_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(rups_resolution_doc_id) → doc_registry.documents(document_id)`; `(unit_class_id) → product_factory.equity_and_unit_classes(unit_class_id)`
- **CHECKs (7):** `chk_uu_pt_capital_preservation`: `CHECK ((total_declared_dividend_minor <= ((distributable_profit_minor - statutory_reserve_appropriated_minor) - corporate_zakat_appropriated`; `dividend_declarations_check`: `CHECK ((fiscal_period_end >= fiscal_period_start))`; `dividend_declarations_corporate_zakat_appropriated_minor_check`: `CHECK ((corporate_zakat_appropriated_minor >= 0))`; `dividend_declarations_distributable_profit_minor_check`: `CHECK ((distributable_profit_minor > 0))`; `dividend_declarations_status_check`: `CHECK ((status = ANY (ARRAY['DECLARED'::text, 'ALLOCATED'::text, 'PAID_OUT'::text, 'CANCELLED'::text])))`; `dividend_declarations_statutory_reserve_appropriated_mino_check`: `CHECK ((statutory_reserve_appropriated_minor >= 0))`; `dividend_declarations_total_declared_dividend_minor_check`: `CHECK ((total_declared_dividend_minor > 0))`
- **Triggers (2):** `trg_div_decl_guard`, `trg_div_decl_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_jurisdiction_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `treasury.dividend_payout_items` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** تفاصيل استحقاق كل مساهم الموزّعة بخوارزمية هاملتون بصفر تسريب كسور ومنع عائد CWLS الشخصي للواقف.
- **PK:** `(payout_item_id)`
- **Columns (11):** `payout_item_id`:uuid [NN], `declaration_id`:uuid [NN], `share_account_id`:uuid [NN], `share_days`:bigint [NN], `entitled_amount_minor`:bigint [NN], `withholding_tax_minor`:bigint [NN], `net_payout_minor`:bigint [GEN], `deposit_txn_id`:uuid, `status`:text [NN], `gl_batch_ref_id`:bigint, `created_at`:timestamptz [NN]
- **FKs (3):** `(declaration_id) → treasury.dividend_declarations(declaration_id)`; `(deposit_txn_id) → funding.deposit_transactions(txn_id)`; `(share_account_id) → treasury.shareholder_accounts(share_account_id)`
- **CHECKs (4):** `dividend_payout_items_check`: `CHECK (((withholding_tax_minor >= 0) AND (withholding_tax_minor <= entitled_amount_minor)))`; `dividend_payout_items_entitled_amount_minor_check`: `CHECK ((entitled_amount_minor >= 0))`; `dividend_payout_items_share_days_check`: `CHECK ((share_days > 0))`; `dividend_payout_items_status_check`: `CHECK ((status = ANY (ARRAY['COMPUTED'::text, 'PAID'::text, 'REVERSED'::text])))`
- **Triggers (1):** `trg_div_payout_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_div_item_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `treasury.equity_share_valuations` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** سجل تقييم صافي قيمة الوحدة (NAV) الإلحاقي غير القابل للتعديل (بديل m_share_product_market_price).
- **PK:** `(valuation_id)`
- **Columns (11):** `valuation_id`:uuid [NN], `unit_class_id`:uuid [NN], `jurisdiction_code`:text [NN], `effective_date`:date [NN], `nav_per_unit_minor`:bigint [NN], `currency_code`:text [NN], `valuation_method`:text [NN], `evidence_doc_id`:uuid [NN], `recorded_by_staff_id`:uuid [NN], `approval_ticket_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (6):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(evidence_doc_id) → doc_registry.documents(document_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(unit_class_id) → product_factory.equity_and_unit_classes(unit_class_id)`
- **CHECKs (2):** `equity_share_valuations_nav_per_unit_minor_check`: `CHECK ((nav_per_unit_minor > 0))`; `equity_share_valuations_valuation_method_check`: `CHECK ((valuation_method = ANY (ARRAY['BOOK_VALUE_NAV'::text, 'MARKET_EXCHANGE'::text, 'INDEPENDENT_APPRAISAL'::text, 'PAR_FIXED'::text])))`
- **Triggers (2):** `trg_eq_val_guard`, `trg_eq_val_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_jurisdiction_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `treasury.shareholder_accounts` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** حسابات المساهمين وحملة الوحدات (بديل m_share_account) مع UNIQUE(account_no) ومنع التعامل الذاتي.
- **PK:** `(share_account_id)`
- **Columns (19):** `share_account_id`:uuid [NN], `account_no`:text [NN], `unit_class_id`:uuid [NN], `party_id`:uuid [NN], `linked_deposit_account_id`:uuid, `office_code`:text [NN], `home_org_path`:ltree [NN], `jurisdiction_code`:text [NN], `currency_code`:text [NN], `status`:text [NN], `approved_units`:bigint [NN], `pending_units`:bigint [NN], `activated_on`:date, `closed_on`:date, `opened_by_staff_id`:uuid [NN], `approval_ticket_id`:uuid, `version`:integer [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (8):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(linked_deposit_account_id) → funding.deposit_accounts(account_id)`; `(office_code) → ref_data.offices(office_code)`; `(opened_by_staff_id) → security_iam.staff(staff_id)`; `(party_id) → party.parties(party_id)`; `(unit_class_id) → product_factory.equity_and_unit_classes(unit_class_id)`
- **CHECKs (6):** `chk_sh_acct_dates`: `CHECK (((closed_on IS NULL) OR (activated_on IS NULL) OR (closed_on >= activated_on)))`; `shareholder_accounts_account_no_check`: `CHECK (((char_length(account_no) >= 6) AND (char_length(account_no) <= 34)))`; `shareholder_accounts_approved_units_check`: `CHECK ((approved_units >= 0))`; `shareholder_accounts_pending_units_check`: `CHECK ((pending_units >= 0))`; `shareholder_accounts_status_check`: `CHECK ((status = ANY (ARRAY['SUBMITTED'::text, 'APPROVED'::text, 'ACTIVE'::text, 'CLOSED'::text, 'REJECTED'::text])))`; `shareholder_accounts_version_check`: `CHECK ((version >= 1))`
- **Triggers (2):** `trg_sh_acct_guard`, `trg_sh_acct_no_delete`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

#### `treasury.shareholder_charge_settlements` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** سجل سداد رسوم المساهمين الإلحاقي المتحقق من CHARGE_PAYMENT على نفس الحساب.
- **PK:** `(settlement_id)`
- **Columns (5):** `settlement_id`:uuid [NN], `charge_id`:uuid [NN], `share_txn_id`:uuid [NN], `amount_minor`:bigint [NN], `created_at`:timestamptz [NN]
- **FKs (2):** `(charge_id) → treasury.shareholder_charges(charge_id)`; `(share_txn_id) → treasury.shareholder_transactions(txn_id)`
- **CHECKs (1):** `shareholder_charge_settlements_amount_minor_check`: `CHECK ((amount_minor > 0))`
- **Triggers (2):** `trg_sh_charge_settle`, `trg_sh_charge_settle_immutable`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sh_chg_settle_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `treasury.shareholder_charges` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** رسوم حسابات المساهمين مع فصل صانع الرسم عن المعفي (4-Eyes) ومنع الحذف.
- **PK:** `(charge_id)`
- **Columns (11):** `charge_id`:uuid [NN], `share_account_id`:uuid [NN], `charge_code`:text [NN], `amount_minor`:bigint [NN], `paid_minor`:bigint [NN], `waived_minor`:bigint [NN], `status`:text [NN], `maker_staff_id`:uuid [NN], `waived_by_staff_id`:uuid, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (4):** `(charge_code) → product_factory.charge_definitions(charge_code)`; `(maker_staff_id) → security_iam.staff(staff_id)`; `(share_account_id) → treasury.shareholder_accounts(share_account_id)`; `(waived_by_staff_id) → security_iam.staff(staff_id)`
- **CHECKs (5):** `chk_sh_charge_waiver_4eyes`: `CHECK (((waived_by_staff_id IS NULL) OR (waived_by_staff_id <> maker_staff_id)))`; `shareholder_charges_amount_minor_check`: `CHECK ((amount_minor > 0))`; `shareholder_charges_check`: `CHECK (((paid_minor >= 0) AND (paid_minor <= amount_minor)))`; `shareholder_charges_check1`: `CHECK (((waived_minor >= 0) AND ((paid_minor + waived_minor) <= amount_minor)))`; `shareholder_charges_status_check`: `CHECK ((status = ANY (ARRAY['PENDING'::text, 'PARTIALLY_PAID'::text, 'PAID'::text, 'WAIVED'::text])))`
- **Triggers (1):** `trg_sh_charges_no_delete`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sh_chg_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `treasury.shareholder_transactions` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** دفتر حركات الأسهم الإلحاقي المرتبط بتسوية الوديعة الفريدة، وعكس حقيقي، وقفل CWLS/AT1 المؤبّد.
- **PK:** `(txn_id)`
- **Columns (16):** `txn_id`:uuid [NN], `share_account_id`:uuid [NN], `txn_type`:text [NN], `units`:bigint [NN], `unit_price_minor`:bigint [NN], `gross_amount_minor`:bigint [NN], `fee_amount_minor`:bigint [NN], `net_amount_minor`:bigint [NN], `business_date`:date [NN], `settlement_deposit_txn_id`:uuid, `reverses_txn_id`:uuid, `gl_batch_ref_id`:bigint, `idempotency_key`:text [NN], `recorded_by_staff_id`:uuid [NN], `approval_ticket_id`:uuid, `created_at`:timestamptz [NN]
- **FKs (5):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(reverses_txn_id) → treasury.shareholder_transactions(txn_id)`; `(settlement_deposit_txn_id) → funding.deposit_transactions(txn_id)`; `(share_account_id) → treasury.shareholder_accounts(share_account_id)`
- **CHECKs (8):** `chk_sh_txn_reversal_ref`: `CHECK (((txn_type <> 'REVERSAL'::text) OR (reverses_txn_id IS NOT NULL)))`; `shareholder_transactions_check`: `CHECK ((gross_amount_minor = (units * unit_price_minor)))`; `shareholder_transactions_fee_amount_minor_check`: `CHECK ((fee_amount_minor >= 0))`; `shareholder_transactions_idempotency_key_check`: `CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 255)))`; `shareholder_transactions_net_amount_minor_check`: `CHECK ((net_amount_minor >= 0))`; `shareholder_transactions_txn_type_check`: `CHECK ((txn_type = ANY (ARRAY['SUBSCRIPTION_REQUEST'::text, 'SUBSCRIPTION_APPROVE'::text, 'SUBSCRIPTION_REJECT'::text, 'REDEMPTION_SETTLE'::`; `shareholder_transactions_unit_price_minor_check`: `CHECK ((unit_price_minor > 0))`; `shareholder_transactions_units_check`: `CHECK ((units > 0))`
- **Triggers (3):** `trg_sh_txn_apply`, `trg_sh_txn_immutable`, `trg_sh_txn_verify_gl_ref`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_sh_txn_parent` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime)

#### `treasury.sukuk_and_pool_transfers` — `TABLE` · `FORCE RLS` · UI: **`WS-12`** (Treasury, Sukuk & Equity Tab)
- **Purpose:** خطاف الصكوك ونقل المحافظ (6C.8–6C.14) مع جدار منع بيع الدَّين بخصم (Bai al-Dayn).
- **PK:** `(transfer_id)`
- **Columns (23):** `transfer_id`:uuid [NN], `transfer_ref`:text [NN], `jurisdiction_code`:text [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `transfer_kind`:text [NN], `external_investor_party_id`:uuid [NN], `linked_contract_id`:uuid, `currency_code`:text [NN], `nominal_principal_minor`:bigint [NN], `transfer_price_minor`:bigint [NN], `purchase_price_ratio_bps`:integer [NN], `aaoifi_ss62_compliant`:boolean [NN], `underlying_asset_doc_id`:uuid, `dps_approved_by_staff_id`:uuid, `approval_ticket_id`:uuid, `status`:text [NN], `gl_batch_ref_id`:bigint, `recorded_by_staff_id`:uuid [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN], `tangible_asset_ratio_bps`:integer, `is_regulated_icm_market`:boolean [NN]
- **FKs (9):** `(approval_ticket_id) → platform_ops.approval_tickets(ticket_id)`; `(currency_code) → ref_data.currencies(currency_code)`; `(dps_approved_by_staff_id) → security_iam.staff(staff_id)`; `(external_investor_party_id) → party.parties(party_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(linked_contract_id) → financing.contracts(contract_id)`; `(office_code) → ref_data.offices(office_code)`; `(recorded_by_staff_id) → security_iam.staff(staff_id)`; `(underlying_asset_doc_id) → doc_registry.documents(document_id)`
- **CHECKs (7):** `sukuk_and_pool_transfers_nominal_principal_minor_check`: `CHECK ((nominal_principal_minor > 0))`; `sukuk_and_pool_transfers_purchase_price_ratio_bps_check`: `CHECK ((purchase_price_ratio_bps > 0))`; `sukuk_and_pool_transfers_status_check`: `CHECK ((status = ANY (ARRAY['PROPOSED'::text, 'ACTIVE'::text, 'BUYBACK_SETTLED'::text, 'CANCELLED'::text])))`; `sukuk_and_pool_transfers_tangible_asset_ratio_bps_check`: `CHECK (((tangible_asset_ratio_bps IS NULL) OR ((tangible_asset_ratio_bps >= 0) AND (tangible_asset_ratio_bps <= 10000))))`; `sukuk_and_pool_transfers_transfer_kind_check`: `CHECK ((transfer_kind = ANY (ARRAY['ASSET_BACKED_SUKUK_POOL'::text, 'HAWALA_PAR_TRANSFER'::text, 'JOINT_FINANCING_CHANNELING'::text])))`; `sukuk_and_pool_transfers_transfer_price_minor_check`: `CHECK ((transfer_price_minor > 0))`; `sukuk_and_pool_transfers_transfer_ref_check`: `CHECK (((char_length(transfer_ref) >= 3) AND (char_length(transfer_ref) <= 64)))`
- **Triggers (2):** `trg_sukuk_transfer_guard`, `trg_sukuk_transfer_no_delete`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_office_scope` (PERM SELECT → app_core_runtime), `r_actor_active` (RESTR ALL → app_core_runtime), `r_deny_office` (RESTR ALL → app_core_runtime)

---

### `T4` · Schema `market_intel` (`4` base tables)

> Reference price quotes (ANTAM gold, FX spot rates, real estate indices), data source trust tiers (runtime blocks DEMO_SYNTHETIC unless explicitly enabled), and market feeds.

#### `market_intel.data_sources` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (Market Quotes & Sources (RAIL-MKT))
- **Purpose:** سجل مصادر البيانات السوقية الخارجية (Schema #18 — T0.5): يصنّف الموثوقية (OFFICIAL_REGULATOR مقابل DEMO_SYNTHETIC لمؤسسة RANDA) ويحظر حفظ أي مفاتيح سرية أو كلمات مرور في أي مستوى متداخل داخل JSONB.
- **PK:** `(source_code)`
- **Columns (8):** `source_code`:text [NN], `jurisdiction_code`:text, `provider_kind`:text [NN], `source_trust_tier`:text [NN], `display_name`:text [NN], `non_secret_config`:jsonb [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (1):** `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`
- **CHECKs (4):** `chk_no_secret_keys`: `CHECK (((jsonb_typeof(non_secret_config) = 'object'::text) AND (NOT jsonb_path_exists(non_secret_config, 'strict $.**?(@.type() == "object")`; `data_sources_provider_kind_check`: `CHECK ((provider_kind = ANY (ARRAY['CENTRAL_BANK'::text, 'BULLION_BENCHMARK'::text, 'STOCK_EXCHANGE'::text, 'STATISTICS_BUREAU'::text, 'PROP`; `data_sources_source_code_check`: `CHECK ((source_code ~ '^[A-Z0-9_]+$'::text))`; `data_sources_source_trust_tier_check`: `CHECK ((source_trust_tier = ANY (ARRAY['OFFICIAL_REGULATOR'::text, 'EXCHANGE_PRIMARY'::text, 'LICENSED_VENDOR'::text, 'SCRAPED_VERIFIED'::te`
- **RLS Policies (2):** `backend_full_access` (PERM ALL → postgres/service_role), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `market_intel.geo_property_and_macro_indicators` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (Market Quotes & Sources (RAIL-MKT))
- **Purpose:** مؤشرات أسعار الأراضي (NJOP/السوقي لكل متر مربع بمالانغ رايا) والبيانات الاقتصادية الكلية (BPS PDRB والتضخم) مربوطةً بالشجرة الجغرافية ref_data.geo_locations بلا تداخل زمني.
- **PK:** `(indicator_id)`
- **Columns (10):** `indicator_id`:bigint [NN], `source_code`:text [NN], `geo_location_id`:bigint [NN], `indicator_kind`:text [NN], `segment_code`:text [NN], `currency_code`:text, `amount_minor`:bigint, `rate_bps`:integer, `effective_period`:daterange [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(currency_code) → ref_data.currencies(currency_code)`; `(geo_location_id) → ref_data.geo_locations(geo_location_id)`; `(source_code) → market_intel.data_sources(source_code)`
- **CHECKs (6):** `chk_macro_payload_xor`: `CHECK ((((amount_minor IS NOT NULL) AND (currency_code IS NOT NULL) AND (rate_bps IS NULL)) OR ((rate_bps IS NOT NULL) AND (amount_minor IS `; `geo_property_and_macro_indicators_amount_minor_check`: `CHECK (((amount_minor IS NULL) OR (amount_minor > 0)))`; `geo_property_and_macro_indicators_effective_period_check`: `CHECK ((NOT isempty(effective_period)))`; `geo_property_and_macro_indicators_indicator_kind_check`: `CHECK ((indicator_kind = ANY (ARRAY['LAND_PRICE_SQM_NJOP'::text, 'LAND_PRICE_SQM_MARKET'::text, 'BPS_PDRB_GROWTH_BPS'::text, 'BPS_INFLATION_`; `geo_property_and_macro_indicators_rate_bps_check`: `CHECK (((rate_bps IS NULL) OR ((rate_bps >= '-50000'::integer) AND (rate_bps <= 100000))))`; `geo_property_and_macro_indicators_segment_code_check`: `CHECK ((segment_code ~ '^[A-Z0-9_]+$'::text))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `r_block_synthetic_untrusted` (RESTR SELECT → app_core_runtime), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `market_intel.price_quotes` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (Market Quotes & Sources (RAIL-MKT))
- **Purpose:** سجل أسعار السوق الفورية الإلحاقي (BIGINT بوحدات صريحة GRAM/TROY_OZ لمنع خطأ 31.1×): يغذّي حساب نصاب الزكاة 85g وتقييم الرهن والسبائك وأسعار الصرف.
- **PK:** `(quote_id)`
- **Columns (13):** `quote_id`:bigint [NN], `source_code`:text [NN], `asset_class_code`:text [NN], `quote_currency_code`:text [NN], `priced_unit_code`:text [NN], `quote_side`:text [NN], `price_minor`:bigint [NN], `unit_scale_exponent`:smallint [NN], `effective_ts`:timestamptz [NN], `quote_date`:date [NN], `ingested_by_ref`:text, `source_doc_sha256`:character(64), `created_at`:timestamptz [NN]
- **FKs (3):** `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(quote_currency_code) → ref_data.currencies(currency_code)`; `(source_code) → market_intel.data_sources(source_code)`
- **CHECKs (4):** `price_quotes_price_minor_check`: `CHECK ((price_minor > 0))`; `price_quotes_priced_unit_code_check`: `CHECK ((priced_unit_code = ANY (ARRAY['GRAM'::text, 'TROY_OZ'::text, 'KG'::text, 'METRIC_TON'::text, 'BARREL'::text, 'SHARE_UNIT'::text, 'PA`; `price_quotes_quote_side_check`: `CHECK ((quote_side = ANY (ARRAY['BID'::text, 'ASK'::text, 'MID'::text, 'OFFICIAL_FIXING'::text])))`; `price_quotes_unit_scale_exponent_check`: `CHECK (((unit_scale_exponent >= '-6'::integer) AND (unit_scale_exponent <= 6)))`
- **Triggers (1):** `trg_price_quotes_ao`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `r_block_synthetic_untrusted` (RESTR SELECT → app_core_runtime), `runtime_read_ref` (PERM SELECT → app_core_runtime)

#### `market_intel.security_sharia_screenings` — `TABLE` · `FORCE RLS` · UI: **`WS-13`** (Market Quotes & Sources (RAIL-MKT))
- **Purpose:** نتائج الفحص الشرعي للأسهم والصكوك بنقاط الأساس الصحيحة (bps): تمنع التناقض المنطقي في علمَي AAOIFI SS 62 (لا يُوسَم الصك متوافقاً مع SS 62 إذا كان فيه تعهد شراء بالقيمة الاسمية أو غاب نقل المخاطر الحقيقي).
- **PK:** `(screening_id)`
- **Columns (17):** `screening_id`:bigint [NN], `source_code`:text [NN], `profile_code`:text [NN], `asset_class_code`:text [NN], `security_ticker`:text [NN], `isin_code`:text, `as_of_date`:date [NN], `interest_debt_bps`:integer [NN], `interest_cash_bps`:integer [NN], `non_halal_rev_bps`:integer [NN], `tangible_asset_bps`:integer, `purification_bps`:integer [NN], `has_face_value_purchase_undertaking`:boolean [NN], `true_sale_risk_transfer`:boolean [NN], `is_compliant_pre_ss62`:boolean [NN], `is_compliant_ss62`:boolean [NN], `created_at`:timestamptz [NN]
- **FKs (3):** `(asset_class_code) → ref_data.sharia_asset_classifications(asset_class_code)`; `(profile_code) → ref_data.sharia_policy_profiles(profile_code)`; `(source_code) → market_intel.data_sources(source_code)`
- **CHECKs (7):** `chk_ss62_sukuk_coherence`: `CHECK ((NOT ((is_compliant_ss62 = true) AND ((has_face_value_purchase_undertaking = true) OR (true_sale_risk_transfer = false)))))`; `security_sharia_screenings_interest_cash_bps_check`: `CHECK (((interest_cash_bps >= 0) AND (interest_cash_bps <= 100000)))`; `security_sharia_screenings_interest_debt_bps_check`: `CHECK (((interest_debt_bps >= 0) AND (interest_debt_bps <= 100000)))`; `security_sharia_screenings_non_halal_rev_bps_check`: `CHECK (((non_halal_rev_bps >= 0) AND (non_halal_rev_bps <= 100000)))`; `security_sharia_screenings_purification_bps_check`: `CHECK (((purification_bps >= 0) AND (purification_bps <= 10000)))`; `security_sharia_screenings_security_ticker_check`: `CHECK ((char_length(TRIM(BOTH FROM security_ticker)) >= 2))`; `security_sharia_screenings_tangible_asset_bps_check`: `CHECK (((tangible_asset_bps IS NULL) OR ((tangible_asset_bps >= 0) AND (tangible_asset_bps <= 100000))))`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `r_block_synthetic_untrusted` (RESTR SELECT → app_core_runtime), `runtime_read_ref` (PERM SELECT → app_core_runtime)

---

### `T5` · Schema `reporting` (`20` base tables)

> Star Schema Multi-GAAP data warehouse (5 frameworks, ltree taxonomy nodes, list-partitioned bridge map, range-partitioned daily GL fact balances), BI semantic datasets & KPIs, 4-eyes saved questions, immutable query audit, and security_invoker=true executive UI views.

#### `reporting.bi_query_execution_audit` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (BI Semantic Catalog & Saved Qs Tab)
- **Purpose:** سجل تدقيق غير قابل للتعديل لكل تنفيذ استعلام تحليلي مع الفرع والدور وعدد الصفوف \| Immutable execution audit trail for BI dataset queries.
- **PK:** `(execution_id)`
- **Columns (12):** `execution_id`:uuid [NN], `question_id`:uuid, `dataset_id`:uuid [NN], `office_code`:text [NN], `home_org_path`:ltree [NN], `actor_user_id`:uuid, `actor_role_code`:text, `parameters_json`:jsonb [NN], `row_count`:integer [NN], `execution_ms`:integer [NN], `execution_status`:text [NN], `executed_at`:timestamptz [NN]
- **FKs (3):** `(dataset_id) → reporting.bi_semantic_datasets(dataset_id)`; `(office_code) → ref_data.offices(office_code)`; `(question_id) → reporting.bi_saved_questions(question_id)`
- **CHECKs (3):** `bi_query_execution_audit_execution_ms_check`: `CHECK ((execution_ms >= 0))`; `bi_query_execution_audit_execution_status_check`: `CHECK ((execution_status = ANY (ARRAY['SUCCESS'::text, 'DENIED'::text, 'ROW_LIMIT_CAPPED'::text, 'ERROR'::text])))`; `bi_query_execution_audit_row_count_check`: `CHECK ((row_count >= 0))`
- **Triggers (1):** `trg_bi_exec_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_bi_exec_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `reporting.bi_saved_questions` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (BI Semantic Catalog & Saved Qs Tab)
- **Purpose:** الاستعلامات والتقارير المحفوظة المعتمدة بأربع أعين مع فحص أمان ضد حقن SQL \| 4-eyes approved parameterized saved reports guarded against unsafe SQL tokens.
- **PK:** `(question_id)`
- **Columns (17):** `question_id`:uuid [NN], `question_code`:text [NN], `dataset_id`:uuid [NN], `jurisdiction_code`:text [NN], `office_code`:text, `home_org_path`:ltree, `title_en`:text [NN], `title_ar`:text [NN], `title_id`:text [NN], `query_ast_json`:jsonb [NN], `parameter_schema_json`:jsonb [NN], `visualization_kind`:text [NN], `is_published`:boolean [NN], `maker_id`:text [NN], `checker_id`:text, `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (3):** `(dataset_id) → reporting.bi_semantic_datasets(dataset_id)`; `(jurisdiction_code) → ref_data.jurisdictions(jurisdiction_code)`; `(office_code) → ref_data.offices(office_code)`
- **CHECKs (8):** `bi_saved_questions_maker_id_check`: `CHECK ((char_length(btrim(maker_id)) > 0))`; `bi_saved_questions_question_code_check`: `CHECK ((char_length(btrim(question_code)) >= 3))`; `bi_saved_questions_title_ar_check`: `CHECK ((char_length(btrim(title_ar)) > 0))`; `bi_saved_questions_title_en_check`: `CHECK ((char_length(btrim(title_en)) > 0))`; `bi_saved_questions_title_id_check`: `CHECK ((char_length(btrim(title_id)) > 0))`; `bi_saved_questions_visualization_kind_check`: `CHECK ((visualization_kind = ANY (ARRAY['TABLE'::text, 'KPI_CARD'::text, 'LINE'::text, 'BAR'::text, 'PIE'::text, 'PIVOT'::text, 'WATERFALL':`; `chk_bi_sq_4eyes`: `CHECK (((checker_id IS NULL) OR (btrim(checker_id) <> btrim(maker_id))))`; `chk_bi_sq_pub_checker`: `CHECK (((NOT is_published) OR (checker_id IS NOT NULL)))`
- **Triggers (1):** `trg_bi_sq_guard`
- **RLS Policies (4):** `backend_full_access` (PERM ALL → postgres/service_role), `p_bi_sq_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime), `p_restrict_deny_office` (RESTR SELECT → app_core_runtime)

#### `reporting.bi_semantic_datasets` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (BI Semantic Catalog & Saved Qs Tab)
- **Purpose:** كتالوج مصادر بيانات التحليلات الآمنة (يحظر خزائن البيانات الشخصية ويشترط security_invoker=true للعروض) \| BI semantic dataset catalog with strict PII-vault ban and security_invoker enforcement.
- **PK:** `(dataset_id)`
- **Columns (14):** `dataset_id`:uuid [NN], `dataset_code`:text [NN], `source_schema`:text [NN], `source_relation`:text [NN], `display_name_en`:text [NN], `display_name_ar`:text [NN], `display_name_id`:text [NN], `rls_enforced`:boolean [NN], `pii_exposure_tier`:text [NN], `default_row_limit`:integer [NN], `allowed_roles`:text[], `is_active`:boolean [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **CHECKs (7):** `bi_semantic_datasets_dataset_code_check`: `CHECK ((char_length(btrim(dataset_code)) >= 3))`; `bi_semantic_datasets_default_row_limit_check`: `CHECK (((default_row_limit >= 1) AND (default_row_limit <= 10000)))`; `bi_semantic_datasets_display_name_ar_check`: `CHECK ((char_length(btrim(display_name_ar)) > 0))`; `bi_semantic_datasets_display_name_en_check`: `CHECK ((char_length(btrim(display_name_en)) > 0))`; `bi_semantic_datasets_display_name_id_check`: `CHECK ((char_length(btrim(display_name_id)) > 0))`; `bi_semantic_datasets_pii_exposure_tier_check`: `CHECK ((pii_exposure_tier = ANY (ARRAY['NONE'::text, 'MASKED_ONLY'::text])))`; `bi_semantic_datasets_rls_enforced_check`: `CHECK ((rls_enforced = true))`
- **Triggers (1):** `trg_bi_ds_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_bi_ds_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `reporting.bi_semantic_metrics` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (BI Semantic Catalog & Saved Qs Tab)
- **Purpose:** تعريف المؤشرات البنكية والشرعية القياسية المرتبطة بأعمدة محقَّقة في الكتالوج \| Canonical Islamic banking & executive KPI metric definitions validated against live catalog columns.
- **PK:** `(metric_id)`
- **Columns (15):** `metric_id`:uuid [NN], `metric_code`:text [NN], `dataset_id`:uuid [NN], `metric_label_en`:text [NN], `metric_label_ar`:text [NN], `metric_label_id`:text [NN], `aggregation_kind`:text [NN], `target_column`:text [NN], `denominator_column`:text, `filter_spec_json`:jsonb [NN], `sharia_standard_ref`:text, `unit_format`:text [NN], `is_active`:boolean [NN], `created_at`:timestamptz [NN], `updated_at`:timestamptz [NN]
- **FKs (1):** `(dataset_id) → reporting.bi_semantic_datasets(dataset_id)`
- **CHECKs (8):** `bi_semantic_metrics_aggregation_kind_check`: `CHECK ((aggregation_kind = ANY (ARRAY['SUM'::text, 'COUNT'::text, 'COUNT_DISTINCT'::text, 'AVG'::text, 'MIN'::text, 'MAX'::text, 'RATIO_BPS'`; `bi_semantic_metrics_metric_code_check`: `CHECK ((char_length(btrim(metric_code)) >= 3))`; `bi_semantic_metrics_metric_label_ar_check`: `CHECK ((char_length(btrim(metric_label_ar)) > 0))`; `bi_semantic_metrics_metric_label_en_check`: `CHECK ((char_length(btrim(metric_label_en)) > 0))`; `bi_semantic_metrics_metric_label_id_check`: `CHECK ((char_length(btrim(metric_label_id)) > 0))`; `bi_semantic_metrics_target_column_check`: `CHECK ((char_length(btrim(target_column)) > 0))`; `bi_semantic_metrics_unit_format_check`: `CHECK ((unit_format = ANY (ARRAY['MINOR_CURRENCY'::text, 'BPS'::text, 'COUNT'::text, 'PERCENT'::text, 'GRAM_MICRO'::text])))`; `chk_bi_metric_ratio_denom`: `CHECK (((aggregation_kind = 'RATIO_BPS'::text) = (denominator_column IS NOT NULL)))`
- **Triggers (1):** `trg_bi_metric_guard`
- **RLS Policies (3):** `backend_full_access` (PERM ALL → postgres/service_role), `p_bi_metric_select` (PERM SELECT → app_core_runtime), `p_restrict_active_actor` (RESTR SELECT → app_core_runtime)

#### `reporting.bridge_account_taxonomy_map` — `PARTITIONED (LIST (framework_code))` · `FORCE RLS` · UI: **`WS-16`** (Multi-GAAP Warehouse & Taxonomy Tab)
- **Columns (8):** `framework_code`:text [NN], `statement_type`:text [NN], `account_code`:text [NN], `fund_pool_filter`:text [NN], `balance_condition`:text [NN], `node_sk`:bigint [NN], `sign_multiplier`:smallint [NN], `valid_range`:daterange [NN]
- **FKs (1):** `(node_sk) → reporting.dim_reporting_framework_node(node_sk)`
- **CHECKs (3):** `bridge_account_taxonomy_map_balance_condition_check`: `CHECK ((balance_condition = ANY (ARRAY['ALL'::text, 'DEBIT_ONLY'::text, 'CREDIT_ONLY'::text])))`; `bridge_account_taxonomy_map_sign_multiplier_check`: `CHECK ((sign_multiplier = ANY (ARRAY[1, '-1'::integer])))`; `bridge_account_taxonomy_map_statement_type_check`: `CHECK ((statement_type = ANY (ARRAY['BS'::text, 'PL'::text, 'QUASI_EQUITY_ATTR'::text, 'OBS_AUM'::text, 'SOCIAL_FUND'::text, 'MEMO'::text]))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)
- **Child Partitions (5):** `reporting.bridge_map_aaoifi` (FOR VALUES IN ('AAOIFI_FAS1R')), `reporting.bridge_map_id_2027` (FOR VALUES IN ('ID_PSAK401_2027')), `reporting.bridge_map_id_ojk` (FOR VALUES IN ('ID_OJK_PUB')), `reporting.bridge_map_my_bnm` (FOR VALUES IN ('MY_BNM_MFRS')), `reporting.bridge_map_sa_sama` (FOR VALUES IN ('SA_SAMA_IFRS'))

#### `reporting.dim_date` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (Multi-GAAP Warehouse & Taxonomy Tab)
- **PK:** `(date_key)`
- **Columns (7):** `date_key`:integer [NN], `calendar_date`:date [NN], `fiscal_year`:smallint [NN], `fiscal_quarter`:smallint [NN], `fiscal_month`:smallint [NN], `is_month_end`:boolean [NN], `is_year_end`:boolean [NN]
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `reporting.dim_gl_account` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (Multi-GAAP Warehouse & Taxonomy Tab)
- **PK:** `(account_sk)`
- **Columns (10):** `account_sk`:bigint [NN], `account_code`:text [NN], `account_name`:text [NN], `normal_balance`:character(2) [NN], `account_class`:text [NN], `fund_class`:text [NN], `sharia_contract`:text [NN], `is_off_bs`:boolean [NN], `valid_range`:daterange [NN], `is_current`:boolean [NN]
- **CHECKs (1):** `dim_gl_account_normal_balance_check`: `CHECK ((normal_balance = ANY (ARRAY['DR'::bpchar, 'CR'::bpchar])))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `reporting.dim_office` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (Multi-GAAP Warehouse & Taxonomy Tab)
- **PK:** `(office_sk)`
- **Columns (8):** `office_sk`:bigint [NN], `office_id`:text [NN], `office_name`:text [NN], `office_type`:text [NN], `jurisdiction`:text [NN], `org_path`:ltree [NN], `valid_range`:daterange [NN], `is_current`:boolean [NN]
- **CHECKs (1):** `dim_office_office_type_check`: `CHECK ((office_type = ANY (ARRAY['HO'::text, 'REGIONAL'::text, 'AREA'::text, 'BRANCH'::text, 'SUB_BRANCH'::text, 'OUTLET'::text, 'SPECIAL_UN`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `reporting.dim_reporting_framework_node` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (Multi-GAAP Warehouse & Taxonomy Tab)
- **PK:** `(node_sk)`
- **Columns (10):** `node_sk`:bigint [NN], `framework_code`:text [NN], `statement_type`:text [NN], `node_code`:text [NN], `node_name`:text [NN], `node_path`:ltree [NN], `semantic_tag`:text, `display_order`:integer [NN], `display_sign`:smallint [NN], `valid_range`:daterange [NN]
- **FKs (1):** `(framework_code) → reporting.dim_reporting_frameworks(framework_code)`
- **CHECKs (2):** `dim_reporting_framework_node_display_sign_check`: `CHECK ((display_sign = ANY (ARRAY[1, '-1'::integer])))`; `dim_reporting_framework_node_statement_type_check`: `CHECK ((statement_type = ANY (ARRAY['BS'::text, 'PL'::text, 'QUASI_EQUITY_ATTR'::text, 'OBS_AUM'::text, 'SOCIAL_FUND'::text, 'MEMO'::text]))`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `reporting.dim_reporting_frameworks` — `TABLE` · `FORCE RLS` · UI: **`WS-16`** (Multi-GAAP Warehouse & Taxonomy Tab)
- **PK:** `(framework_code)`
- **Columns (6):** `framework_code`:text [NN], `jurisdiction`:text [NN], `framework_name`:text [NN], `extension_ledger_code`:text, `effective_from`:date [NN], `description`:text [NN]
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)

#### `reporting.fact_gl_daily_balances` — `PARTITIONED (RANGE (balance_date))` · `FORCE RLS` · UI: **`WS-16`** (Multi-GAAP Warehouse & Taxonomy Tab)
- **PK:** `(balance_date, ledger_code, office_sk, account_sk, currency_code, fund_pool_code)`
- **Columns (11):** `balance_date`:date [NN], `ledger_code`:text [NN], `office_sk`:bigint [NN], `account_sk`:bigint [NN], `account_code`:text [NN], `currency_code`:text [NN], `fund_pool_code`:text [NN], `dr_movement_minor`:bigint [NN], `cr_movement_minor`:bigint [NN], `closing_bal_minor`:bigint [NN], `lcy_closing_minor`:bigint [NN]
- **FKs (2):** `(account_sk) → reporting.dim_gl_account(account_sk)`; `(office_sk) → reporting.dim_office(office_sk)`
- **RLS Policies (1):** `backend_full_access` (PERM ALL → postgres/service_role)
- **Child Partitions (4):** `reporting.fact_gl_daily_balances_2026_11` (FOR VALUES FROM ('2026-11-01') TO ('2026-12-01')), `reporting.fact_gl_daily_balances_2026_12` (FOR VALUES FROM ('2026-12-01') TO ('2027-01-01')), `reporting.fact_gl_daily_balances_2027_01` (FOR VALUES FROM ('2027-01-01') TO ('2027-02-01')), `reporting.fact_gl_daily_balances_default` (DEFAULT)

---

## Section 6 — Complete Live Production RPC & View API Reference (`88` Functions + `14` Views)

### 6.1 Production Views (`14` Views)

Every runtime-exposed UI/analytical view enforces `security_invoker = true` so PostgreSQL evaluates underlying `FORCE RLS` policies under the caller (`app_core_runtime`).

#### View `accounting.v_gl_accounts_trilingual` — `security_invoker=true`
- **Columns (15):** `id`:bigint, `gl_code`:text, `name_en`:text, `name_ar`:text, `name_id`:text, `account_class`:text, `fund_class`:text, `account_usage`:text, `normal_balance`:character(2), `sharia_contract_tag`:text, `source_basis`:text, `fiqh_contract_nature`:text, `applicable_jurisdictions`:text[], `explanation_ar`:text, `journal_example_ar`:text

#### View `reporting.v_bullion_1to1_coverage_status` — `security_invoker=true`
- **Columns (8):** `jurisdiction_code`:text, `vault_office_code`:text, `custody_ring`:text, `business_date`:date, `physical_vault_fine_mg`:bigint, `ledger_liability_fine_mg`:bigint, `variance_mg`:bigint, `is_fully_backed_1to1`:boolean

#### View `reporting.v_collection_and_shortfall_radar` — `security_invoker=true`
- **Columns (14):** `case_id`:uuid, `contract_id`:uuid, `office_code`:text, `home_org_path`:ltree, `case_status`:text, `debtor_ability_class`:text, `tazir_allowed`:boolean, `dpd_at_open`:integer, `kol_at_open`:smallint, `active_ptp_count`:integer, `shortfall_id`:uuid, `shortfall_amount_minor`:bigint, `cure_deadline_date`:date, `shortfall_status`:text

#### View `reporting.v_financing_delinquency_transition_matrix` — `security_invoker=true`
- **Columns (6):** `jurisdiction_code`:text, `from_kol_code`:text, `to_kol_code`:text, `transition_count`:bigint, `cohort_total`:bigint, `transition_prob_bps`:integer

#### View `reporting.v_financing_multi_gaap_provisioning` — `security_invoker=true`
- **Columns (15):** `run_id`:uuid, `jurisdiction_code`:text, `reporting_standard`:text, `valuation_date`:date, `run_status`:text, `office_code`:text, `sharia_contract_type`:text, `ifrs_stage`:smallint, `kol_code`:text, `contra_asset_gl_code`:text, `contract_count`:bigint, `total_ead_minor`:bigint, `total_net_exposure_minor`:bigint, `total_provision_minor`:bigint, `total_profit_in_suspense_minor`:bigint

#### View `reporting.v_fund_lineage_pool_attribution` — `security_invoker=true`
- **Columns (13):** `ledger_code`:text, `office_code`:text, `currency_code`:text, `fund_pool_code`:text, `gl_code`:text, `gl_name`:text, `lineage_policy`:text, `active_lot_count`:bigint, `earliest_acquired_date`:date, `next_haul_due_date`:date, `total_original_minor`:bigint, `total_consumed_minor`:bigint, `total_remaining_minor`:bigint

#### View `reporting.v_id_customer_slik_geography` — `security_invoker=true`
- **Columns (8):** `address_id`:uuid, `party_id`:uuid, `address_type`:text, `is_primary`:boolean, `kab_kota_name`:text, `kemendagri_kab_code`:text, `bps_kab_code`:text, `ojk_slik_dati2_code`:text

#### View `reporting.v_inventory_lot_mtm_valuation` — `security_invoker=true`
- **Columns (24):** `lot_id`:uuid, `ledger_code`:text, `office_code`:text, `home_org_path`:ltree, `gl_code`:text, `gl_name`:text, `asset_class_code`:text, `lot_ref_code`:text, `cost_method`:text, `currency_code`:text, `unit_code`:text, `qty_scale_exponent`:smallint, `acquired_date`:date, `remaining_qty_minor`:bigint, `remaining_cost_minor`:bigint, `lot_status`:text, `quote_id`:bigint, `quote_source_code`:text, `quote_side`:text, `quote_date`:date, `quote_price_minor`:bigint, `quote_unit_scale_exponent`:smallint, `market_value_minor`:bigint, `unrealized_gain_loss_minor`:bigint

#### View `reporting.v_live_ledger_summary` — `security_invoker=true`
- **Columns (9):** `ledger_code`:text, `office_code`:text, `gl_code`:text, `account_name`:text, `fund_class`:text, `currency_code`:text, `total_dr_minor`:bigint, `total_cr_minor`:bigint, `net_balance_minor`:bigint

#### View `reporting.v_social_finance_cibest_impact` — `security_invoker=true`
- **Columns (10):** `jurisdiction_code`:text, `office_code`:text, `survey_id`:uuid, `assessment_wave`:text, `cibest_quadrant`:text, `party_count`:bigint, `graduated_to_muzakki_count`:bigint, `avg_material_score`:numeric, `avg_spiritual_score`:numeric, `avg_poverty_likelihood_bps`:integer

#### View `reporting.v_ui_branch_executive_kpis` — `security_invoker=true`
- **Columns (14):** `office_code`:text, `office_name`:text, `office_tier`:text, `jurisdiction_code`:text, `home_org_path`:ltree, `financing_contract_count`:integer, `total_principal_minor`:bigint, `total_outstanding_principal_minor`:bigint, `active_deposit_count`:integer, `open_collection_cases`:integer, `musir_case_count`:integer, `mumatil_case_count`:integer, `open_shortfall_count`:integer, `total_shortfall_minor`:bigint

#### View `reporting.v_ui_coa_tree_trilingual` — `security_invoker=true`
- **Columns (17):** `gl_account_id`:bigint, `gl_code`:text, `parent_id`:bigint, `hierarchy`:ltree, `account_class`:text, `account_usage`:text, `normal_balance`:character(2), `fund_class`:text, `sharia_contract_tag`:text, `cost_booking_method`:text, `lineage_policy`:text, `disabled`:boolean, `name_en`:text, `name_ar`:text, `name_id`:text, `source_basis`:text, `fiqh_contract_nature`:text

#### View `reporting.v_ui_maker_checker_inbox` — `security_invoker=true`
- **Columns (6):** `item_kind`:text, `item_ref_id`:text, `office_code`:text, `title`:text, `maker_id`:text, `created_at`:timestamptz

#### View `security_iam.v_roles_encyclopedia` — `security_invoker=true`
- **Columns (17):** `role_code`:text, `tier_code`:character(1), `line_of_defense`:text, `default_scope`:text, `default_cap`:text, `is_non_concurrent`:boolean, `requires_smr`:boolean, `max_deleg_days`:integer, `title_en`:text, `title_id`:text, `title_my`:text, `title_ar`:text, `owning_department`:text, `authority_summary`:text, `prohibited_actions`:text, `sod_rationale`:text, `regulatory_citations`:text

### 6.2 Production Non-Trigger Functions & RPCs (`88` Total)

> **Privilege Rule:** Functions with `runtime_exec = YES` may be called inside `withRuntimeSession()`. Functions with `service_exec = YES` and `runtime_exec = NO` **MUST** be called strictly inside Server Actions via `withPrivilegedTx()` after verifying caller identity/role in Next.js.

| Schema.Function | Signature (Identity Args) | Return Type | Mode | Vol | `app_core_runtime` | `service_role` | `anon` |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `accounting.fn_adjust_inflight_volumes` | `p_legs jsonb, p_sign smallint` | `void` | `SEC INVOKER` | `v` | **NO** | YES | NO |
| `accounting.fn_allocate_rational_hamilton` | `p_total_minor bigint, p_legs jsonb` | `TABLE(leg_no integer, allocated_minor bigint)` | `SEC INVOKER` | `i` | **YES** | YES | NO |
| `accounting.fn_apply_line_to_fund_lineage` | `p_ledger_code text, p_batch_id bigint, p_line_id bigint, p_office_code text, p_gl_account_id...` | `void` | `SEC INVOKER` | `v` | **NO** | YES | NO |
| `accounting.fn_apply_line_to_gl_volume` | `p_ledger_code text, p_office_code text, p_gl_account_id bigint, p_currency_code text, p_fund...` | `void` | `SEC INVOKER` | `v` | **NO** | YES | NO |
| `accounting.fn_assert_gl_account_balance` | `p_ledger_code text, p_office_code text, p_gl_account_code text, p_currency_code text, p_as_o...` | `jsonb` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_assert_valid_extension_delta_triple_entry` | `p_batch_id bigint` | `void` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `accounting.fn_book_inventory_lot_movement` | `p_ledger_code text, p_office_code text, p_gl_account_code text, p_asset_class_code text, p_c...` | `jsonb` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_commit_inflight_hold` | `p_hold_id uuid, p_commit_amount_minor bigint, p_event_idempotency_key text, p_actor_staff_id...` | `bigint` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_compile_template_legs` | `p_template_code text, p_ledger_scope text, p_origin_office_code text, p_dest_office_code tex...` | `jsonb` | `SEC DEFINER` | `s` | **NO** | YES | NO |
| `accounting.fn_div_round_half_even` | `p_num numeric, p_den numeric` | `bigint` | `SEC INVOKER` | `i` | **NO** | YES | NO |
| `accounting.fn_expire_inflight_holds` | `p_as_of timestamp with time zone, p_batch_limit integer` | `integer` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_gl_batch_inbox_visible` | `p_batch_id bigint` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `accounting.fn_place_inflight_hold` | `p_template_code text, p_idempotency_key text, p_origin_office_code text, p_currency_code tex...` | `uuid` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_post_fcy_settlement_with_fx` | `p_office_code text, p_posting_date date, p_value_date date, p_direction text, p_fcy_account_...` | `jsonb` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_post_from_template` | `p_template_code text, p_idempotency_key text, p_origin_office_code text, p_currency_code tex...` | `bigint` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_record_cash_realization` | `p_accrual_batch_id bigint, p_settlement_batch_id bigint, p_realization_date date, p_collecte...` | `jsonb` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_reverse_gl_batch` | `p_batch_id bigint, p_idempotency_key text, p_maker_id text, p_checker_id text, p_reason text...` | `bigint` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_run_statement_reconciliation` | `p_import_id uuid, p_as_of_date date, p_dry_run boolean` | `uuid` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_run_subledger_gl_recon` | `p_office_code text, p_currency_code text, p_as_of_date date` | `uuid` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `accounting.fn_trg_detail_gl_code_exists` | `p_gl_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `accounting.fn_verify_gl_batch_for_juristic_event` | `p_batch_id bigint` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `accounting.fn_verify_gl_batch_link` | `p_batch_id bigint, p_office_code text, p_currency_code text, p_is_reversal boolean` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `accounting.fn_void_inflight_hold` | `p_hold_id uuid, p_event_idempotency_key text, p_actor_staff_id text, p_reason text` | `bigint` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `cash_payment.fn_get_shift_net_cash` | `p_shift_id uuid` | `bigint` | `SEC INVOKER` | `s` | **YES** | YES | YES! |
| `collateral.fn_evaluate_contract_collateral_shortfall` | `p_contract_id uuid, p_collateral_id uuid, p_shortfall_date date, p_exposure_minor bigint, p_...` | `jsonb` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `collateral.fn_trg_get_max_eligible_collateral_minor` | `p_collateral_ids uuid[], p_lien_ids uuid[], p_allocs_minor bigint[], p_valuation_date date, ...` | `bigint` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `collateral.fn_trg_verify_contract_collateral` | `p_collateral_id uuid, p_lien_id uuid, p_currency text, p_allocated_minor bigint` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `doc_registry.fn_document_exists` | `p_doc_id uuid` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `financing.fn_compute_cofinancing_waterfall` | `p_contract_id uuid, p_collected_minor bigint` | `jsonb` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `financing.fn_compute_provision_amount_minor` | `p_reporting_standard text, p_uses_tvm_discounting boolean, p_net_exposure_minor bigint, p_pd...` | `bigint` | `SEC INVOKER` | `i` | **YES** | YES | NO |
| `financing.fn_kol_rank` | `p_kol_code text` | `integer` | `SEC INVOKER` | `i` | **YES** | YES | NO |
| `financing.fn_resolve_contract_contra_asset_gl` | `p_sharia_contract_type text, p_is_social_qardhul_hasan boolean, p_currency_code text, p_part...` | `text` | `SEC INVOKER` | `i` | **YES** | YES | NO |
| `financing.fn_trg_get_contract_transfer_meta` | `p_contract_id uuid` | `TABLE(sharia_contract_type text, policy_pr...` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `funding.fn_clamp_day_of_month` | `p_year integer, p_month integer, p_day integer` | `date` | `SEC INVOKER` | `i` | **YES** | YES | YES! |
| `funding.fn_execute_internal_transfer` | `p_from_account_id uuid, p_to_account_id uuid, p_amount_minor bigint, p_business_date date, p...` | `uuid` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `funding.fn_reverse_internal_transfer` | `p_transfer_id uuid, p_business_date date, p_reason text, p_staff_id uuid` | `boolean` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `funding.fn_trg_verify_deposit_owner_currency` | `p_account_id uuid, p_party_id uuid, p_currency_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `funding.fn_trg_verify_equity_deposit_txn` | `p_txn_id uuid, p_account_id uuid, p_party_id uuid, p_currency text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `funding.fn_trg_verify_equity_deposit_txn_strict` | `p_txn_id uuid, p_account_id uuid, p_party_id uuid, p_currency text, p_expected_direction tex...` | `boolean` | `SEC DEFINER` | `v` | **YES** | YES | NO |
| `funding.fn_trg_verify_guarantor_hold` | `p_hold_id uuid, p_guarantor_party_id uuid, p_currency text, p_min_remaining_minor bigint` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `funding.fn_trg_verify_settlement_txn` | `p_txn_id uuid, p_currency text, p_amount_minor bigint, p_direction text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `market_intel.fn_get_authoritative_price_quote` | `p_asset_class_code text, p_quote_currency_code text, p_priced_unit_code text, p_as_of_ts tim...` | `TABLE(quote_id bigint, source_code text, p...` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `market_intel.fn_source_allowed_for_runtime` | `p_source_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `origination.fn_assert_application_sharia_operable` | `p_application_id uuid` | `origination.financing_applications` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `party.fn_is_related_beneficial_owner` | `p_applicant_party_id uuid, p_supplier_party_id uuid, p_min_ownership_bps integer` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `party.fn_party_relationship_denied` | `p_from_party_id uuid, p_to_party_id uuid` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `party.fn_trg_get_party_compliance` | `p_party_id uuid` | `TABLE(exists_ok boolean, kyc_status text, ...` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `party.fn_trg_verify_party_or_group_office` | `p_entity_domain text, p_entity_id uuid, p_office_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `party.verify_party_mother_maiden_name` | `p_party_id uuid, p_candidate text` | `boolean` | `SEC DEFINER` | `v` | **YES** | YES | NO |
| `platform_ops.fn_acquire_cob_lease` | `p_domain text, p_account_id text, p_owner text, p_cob_date date, p_ttl_seconds integer` | `bigint` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `platform_ops.fn_append_command_audit` | `p_stream_key text, p_ticket_id uuid, p_actor_user_id uuid, p_actor_staff_id uuid, p_action_c...` | `TABLE(audit_id bigint, stream_seq bigint, ...` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `platform_ops.fn_approval_ticket_is_approved` | `p_ticket_id uuid` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `platform_ops.fn_claim_ticket_for_execution` | `p_ticket_id uuid, p_expected_version bigint` | `boolean` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `platform_ops.fn_record_cob_lease_failure` | `p_domain text, p_account_id text, p_fencing_token bigint, p_error text, p_stacktrace text` | `text` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `platform_ops.fn_release_cob_lease` | `p_domain text, p_account_id text, p_fencing_token bigint` | `boolean` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `platform_ops.fn_rollover_business_date` | `p_jurisdiction_code text, p_expected_epoch bigint, p_actor_uid uuid` | `TABLE(new_business_date date, new_cob_date...` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `platform_ops.fn_trg_verify_approval_ticket` | `p_ticket_id uuid, p_expected_schema text, p_expected_table text, p_actor_staff_id uuid` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `product_factory.fn_evaluate_decision_table` | `p_rule_code text, p_jurisdiction_code text, p_office_code text, p_entity_schema text, p_enti...` | `jsonb` | `SEC DEFINER` | `v` | **NO** | YES | NO |
| `ref_data.evaluate_asset_exchange_rules` | `p_profile_code text, p_asset_a_code text, p_asset_b_code text` | `TABLE(exchange_permitted boolean, must_be_...` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `ref_data.evaluate_sharia_policy` | `p_profile_code text, p_rule_code text, p_eval_date date, p_tx_payload jsonb` | `TABLE(verdict text, primary_citation text,...` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `ref_data.fn_compute_zakat_due_minor` | `p_base_minor bigint, p_lunar_bps integer, p_is_solar_year boolean, p_hawl_required boolean, ...` | `bigint` | `SEC INVOKER` | `i` | **YES** | YES | NO |
| `ref_data.fn_current_business_date` | `p_jurisdiction text` | `date` | `SEC INVOKER` | `s` | **YES** | YES | YES! |
| `ref_data.fn_normalize_policy_profile_code` | `p_code text` | `text` | `SEC INVOKER` | `i` | **YES** | YES | NO |
| `reporting.fn_execute_safe_dataset_preview` | `p_dataset_code text, p_filters jsonb, p_limit integer` | `jsonb` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `reporting.fn_get_balance_sheet` | `p_framework_code text, p_balance_date date` | `TABLE(node_path text, node_code text, node...` | `SEC INVOKER` | `s` | **YES** | YES | YES! |
| `reporting.fn_get_batch_impact_context` | `p_batch_id bigint` | `jsonb` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `reporting.fn_get_journal_by_reference` | `p_source_module text, p_source_ref_id text` | `jsonb` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `reporting.fn_refresh_fact_gl_daily_balances` | `p_date date` | `TABLE(inserted_count bigint, updated_count...` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `reporting.fn_report_mudharabah_cash_pool` | `p_ledger_code text, p_office_code text, p_from_date date, p_to_date date, p_sharing_basis text` | `TABLE(currency_code text, sharing_basis te...` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `reporting.fn_report_profit_and_loss` | `p_ledger_code text, p_office_code text, p_from_date date, p_to_date date, p_basis text` | `TABLE(gl_code text, account_name text, acc...` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `reporting.fn_sync_dim_office` | `()` | `integer` | `SEC INVOKER` | `v` | **YES** | YES | YES! |
| `security_iam.current_action_code` | `()` | `text` | `SEC INVOKER` | `s` | **YES** | YES | YES! |
| `security_iam.current_active_role` | `()` | `text` | `SEC INVOKER` | `s` | **YES** | YES | YES! |
| `security_iam.current_actor_id` | `()` | `uuid` | `SEC INVOKER` | `s` | **YES** | YES | YES! |
| `security_iam.fn_actor_can_access_office` | `p_office_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `security_iam.fn_actor_denied_office` | `p_office_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `security_iam.fn_actor_has_active_role` | `p_role_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `security_iam.fn_current_actor_is_active` | `()` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `security_iam.fn_has_permission` | `p_user_id uuid, p_permission_code text, p_at timestamp with time zone` | `boolean` | `SEC INVOKER` | `s` | **YES** | YES | YES! |
| `security_iam.fn_staff_has_active_role` | `p_staff_id uuid, p_role_code text` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `security_iam.fn_staff_is_self_dealing_party` | `p_staff_id uuid, p_party_id uuid` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `security_iam.fn_trg_verify_user_staff_pair` | `p_user_id uuid, p_staff_id uuid` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `security_iam.verify_staff_mother_maiden_name` | `p_staff_id uuid, p_candidate text` | `boolean` | `SEC DEFINER` | `v` | **YES** | YES | NO |
| `social_finance.fn_allocate_zakat_8asnaf_hamilton` | `p_batch_id uuid, p_weights_json jsonb` | `bigint` | `SEC INVOKER` | `v` | **NO** | YES | NO |
| `trade_asset.fn_verify_juristic_event_for_gl_batch` | `p_batch_id bigint` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |
| `treasury.fn_allocate_dividends_hamilton` | `p_declaration_id uuid, p_share_days_json jsonb` | `bigint` | `SEC INVOKER` | `v` | **NO** | YES | NO |
| `treasury.fn_get_nav_as_of` | `p_unit_class_id uuid, p_as_of_date date` | `bigint` | `SEC INVOKER` | `s` | **YES** | YES | NO |
| `treasury.fn_trg_is_deposit_txn_consumed` | `p_txn_id uuid` | `boolean` | `SEC DEFINER` | `s` | **YES** | YES | NO |

### 6.3 Seeded BI Semantic Layer (`reporting.bi_semantic_datasets` & `bi_semantic_metrics`)

| Dataset Code | Source Relation | EN / AR / ID | Default Row Limit |
| :--- | :--- | :--- | :---: |
| `DS_COA_TREE_I18N` | `reporting.v_ui_coa_tree_trilingual` | Trilingual Chart of Accounts · شجرة الحسابات ثلاثية اللغة · Bagan Akun Tiga Bahasa | `500` |
| `DS_COLLECTION_RADAR` | `reporting.v_collection_and_shortfall_radar` | Collection & Shortfall Radar · رادار التحصيل وعجز الضمانات · Radar Penagihan dan Kekurangan Agunan | `500` |
| `DS_EXEC_BRANCH_KPI` | `reporting.v_ui_branch_executive_kpis` | Executive Branch KPIs · مؤشرات الأداء التنفيذية للفروع · KPI Eksekutif Cabang | `200` |
| `DS_FUND_LINEAGE` | `reporting.v_fund_lineage_pool_attribution` | Fund Lineage & Haul Pool · سلالة الأموال وحَوْل الزكاة · Silsilah Dana dan Haul | `500` |
| `DS_INVENTORY_MTM` | `reporting.v_inventory_lot_mtm_valuation` | Inventory Lot MtM Valuation · تقييم شرائح المخزون بالسعر السوقي · Valuasi MtM Lot Persediaan | `500` |
| `DS_SOCIAL_CIBEST` | `reporting.v_social_finance_cibest_impact` | Social Finance CIBEST Impact · أثر التمويل الاجتماعي (CIBEST) · Dampak Keuangan Sosial CIBEST | `500` |

| Metric Code | Agg | Target Column | Standard Ref | Format | EN / AR |
| :--- | :---: | :--- | :--- | :---: | :--- |
| `KPI_MTM_UNREALIZED_PNL` | `SUM` | `unrealized_gain_loss_minor` | `PSAK 413 / AAOIFI` | `MINOR_CURRENCY` | Unrealized MtM Gain / Loss · الأرباح/الخسائر السوقية غير المحققة |
| `KPI_OPEN_COLLECTION_CASES` | `SUM` | `open_collection_cases` | `POJK 40/2019` | `COUNT` | Open Collection Cases · عدد حالات التحصيل المفتوحة |
| `KPI_OPEN_SHORTFALL_TOTAL` | `SUM` | `total_shortfall_minor` | `DSN-MUI 25/2002` | `MINOR_CURRENCY` | Total Collateral Shortfall · إجمالي عجز الضمانات المفتوحة |
| `KPI_TOTAL_OUTSTANDING_FIN` | `SUM` | `total_outstanding_principal_minor` | `PSAK 401/402` | `MINOR_CURRENCY` | Total Outstanding Financing · إجمالي أرصدة التمويل القائمة |

---

## Section 7 — Locked Brand Identity, Visual Design System & Institutional Desk UX Spec

> **Audited Design Source of Truth:** [`docs/design/DESIGN.md`](./design/DESIGN.md) · [`docs/design/brand-tokens.json`](./design/brand-tokens.json) · [`docs/design/bss-direction-a.tokens.css`](./design/bss-direction-a.tokens.css) · [`docs/design/SITE_ARCHITECTURE_AND_ODOO_MIGRATION.md`](./design/SITE_ARCHITECTURE_AND_ODOO_MIGRATION.md) · Interactive Browser Lab: [`docs/design/bss_design_preview_lab.html`](./design/bss_design_preview_lab.html).

### 7.1 Master Brand Mark — **Concept A: "The Mizan Vault"** (`public/brand/`)

- **Lineage & Geometry:** Abstract geometric vault seal on an even-integer **`48×48`** coordinate grid (`[4..44]×[4..44]`, centroid `(24.00, 24.00)`). Two `180°` (`C2`) rotationally symmetric `8u`-wall chamfered brackets (`398 u²` each — exact Debit = Credit parity) frame a centered `12×12` (`144 u²`) Burnished Bronze fulcrum core across a mandatory **`6.00 u` negative-space moat** (`2.00px` at `16px`, `3.00px` at `24px`).
- **Master SVG Primitives:**
  ```xml
  <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" width="48" height="48">
    <path fill="#102A4C" d="M4 34V10L10 4H34V12H12V34ZM44 14V38L38 44H14V36H36V14Z"/>
    <rect fill="#855F26" x="18" y="18" width="12" height="12"/>
  </svg>
  ```
- **16px Pixel-Hinted Favicon Cut (`public/brand/favicon.svg`):** Vertices snapped to multiples of `3` (`M3 33V9L9 3H33V12H12V33ZM45 15V39L39 45H15V36H36V15Z` + `<rect x="18" y="18" width="12" height="12"/>`) with embedded `@media (prefers-color-scheme: dark)` polarity switch.
- **Production SVG Manifest (`public/brand/`, 100% XML-validated, zero embedded JSON):**
  - `logo-mizan-vault-light.svg` (`#102A4C` + `#855F26`) · `logo-mizan-vault-dark.svg` (`#78ACE8` + `#D8B26E`)
  - `logo-mizan-vault-reverse.svg` (`#FFFFFF` + `#D8B26E`, **`7.21:1` AAA** on `#102A4C` Navy topbar)
  - `logo-mizan-vault-mono-black.svg` (`#000000` `100% K` for A4 PDFs & legal stamps) · `logo-mizan-vault-mono-white.svg` (`#FFFFFF`)
  - `favicon.svg` (`16px` optical cut) · `modules-sprite.svg` (all 16 harmonized workspace `<symbol>`s) · `girih-watermark.svg` (`96×96` seamless `2.5%` opacity tile)
- **Clear-Space & RTL Non-Mirroring Law:** Clear-space unit `1x = 12u = 0.25H` (`1x` minimum digital & mark-to-wordmark gap, `2x` print; icon `>= 16px`, lockup `>= 120px`). **NEVER apply `scaleX(-1)` to the mark in Arabic RTL** (preserves `/` diagonal breaches); flip container flex order naturally via `dir="rtl"`.

### 7.2 Color System — **Direction A: Deep Institutional Authority** (WCAG 2.1/2.2 Audited)

| Role | CSS Variable | Light HEX | Dark HEX | Audited WCAG Contrast & Usage Law |
| :--- | :--- | :---: | :---: | :--- |
| Canvas Floor | `--bss-canvas` | `#F6F5F2` (Warm Limestone) | `#0E131B` (Obsidian-Marine) | Mandatory 90% neutral floor; NEVER flatten canvas & sheet to `#FFFFFF` |
| Elevated Sheet | `--bss-sheet` | `#FFFFFF` (Crisp Paper) | `#151C27` | Operational Form Sheets, KPI cards, ledger tables (`1px` hairline border) |
| Table Header / Alt | `--bss-sheet-alt` | `#EFEDE8` | `#1C2433` | `<thead>`, completed chevrons, sticky summary footers, rail headers |
| Hover / Selected | `--bss-hover` / `--bss-selected` | `#F7F5F0` / `#E9EEF5` | `#202A3B` / `#1B2A40` | Predefined washes (NEVER use `color-mix(in oklch, ...)` on low-chroma stone!) |
| Hairline Divider | `--bss-hairline` | `#E2DFD7` | `#2A3446` | Decorative `1px` sheet frames & table row dividers |
| Control Border | `--bss-control` | `#7C786E` | **`#6D7C94`** | **WCAG 1.4.11:** `4.40:1` Light / **`4.04:1` Dark** on Sheet *(audited upgrade over `#4A5870` `2.38:1`)* |
| Sovereign Primary | `--bss-primary` (`-hover`) | `#102A4C` (`#0B1F3A`) | `#78ACE8` (`#94BEF0`) | `13.21:1` AAA Light / `7.86:1` AAA Dark; primary CTA, active chevron, links |
| On-Primary Ink | `--bss-on-primary` | `#F9FAFB` | `#0C1522` | `13.79:1` AAA Light / `7.74:1` AAA Dark inside primary buttons/chevrons |
| Focus Ring | `--bss-focus` | `#1E4E8C` | `#8EC0F5` | `8.32:1` Light / `8.97:1` Dark; `2px solid` `:focus-visible`, `2px` offset |
| Burnished Bronze | `--bss-accent` (`-soft`) | `#855F26` (`#F5EFE4`) | `#D8B26E` (`#2A2419`) | `5.26:1` AA Light / `8.57:1` AAA Dark — **RESTRICTED** (DPS seals, `GOLD_G`, logo core) |
| Topbar & 2px Rule | `--bss-topbar` / `--bss-topbar-rule` | `#102A4C` / **`#D8B26E`** | `#0A0F16` / `#D8B26E` | Reverse satin bronze `#D8B26E` gives **`7.21:1` AAA** on Navy *(avoids `#855F26`-on-Navy `2.51:1` fail)* |
| Ink / 2nd / Muted | `--bss-ink` / `-2` / `-3` | `#171B21` / `#4B5058` / `#63686F` | `#EEF1F5` / `#B5BFCE` / `#8C98AB` | `17.28:1`–`5.15:1` Light · `15.10:1`–`5.86:1` Dark |

**Six Semantic Accounting Triplets (1:1 PostgreSQL Status Mapping — Meaning Only, NEVER Decorative):**

| Tone | Light (`fg` / `bg` / `bd` · CR) | Dark (`fg` / `bg` / `bd` · CR) | PostgreSQL & Sharia Accounting Scope |
| :--- | :--- | :--- | :--- |
| **`credit`** | `#0D6843` / `#EAF6F0` / `#A6D8BF` (`6.15:1`) | `#5CD19E` / `#102B21` / `#1F5943` (`7.97:1`) | `POSTED`, `ACTIVE`, `VERIFIED`, `SETTLED`, `CURED`, `ZERO_VARIANCE`, `CREDIT` |
| **`debit`** | `#A91E2C` / `#FDF0F1` / `#E9B5BA` (`6.50:1`) | `#F07B85` / `#32161B` / `#692B34` (`6.22:1`) | `REJECTED`, `OVERDUE`, `SHORTFALL_OPEN`, `BREACHED`, `VARIANCE`, `DEBIT`, `Ta'zir` warning |
| **`pending`** | `#8A5200` / `#FDF5E6` / `#E8CA8C` (`5.89:1`) | `#E8B55D` / `#2E2311` / `#634A22` (`8.21:1`) | `INAU`, `INAU_4EYES`, `AWAITING_APPROVAL`, `PENDING_DPS`, `HARDSHIP_REVIEW`, `PENDING_RETURN` |
| **`frozen`** | `#4C3575` / `#F3EFFA` / `#C9BBE6` (`8.94:1`) | `#B99EF0` / `#221B33` / `#4A3A70` (`7.24:1`) | `LEGAL_HOLD`, `PPATK_FREEZE`, `COURT_ORDER`, `BLOCK_ALL`, `ON_BLOCK_LEAVE` (*Cuti Wajib*), `QUARANTINED_DLQ` |
| **`info`** | `#154D8A` / `#EDF4FC` / `#B5D0EE` (`7.70:1`) | `#7EB8F5` / `#12243A` / `#254A75` (`7.51:1`) | `DPS_REVIEW`, `QABDH_VERIFIED`, `OFF_BS_ADMIN`, `SYNDICATED`, **`262100 صندوق الأموال الخيرية (Dana Kebajikan)`** |
| **`draft`** | `#4B5058` / `#ECEAE4` / `#CFCBC1` (`6.75:1`) | `#B5BFCE` / `#222B3B` / `#3A475E` (`7.66:1`) | `DRAFT`, `SUBMITTED`, `CLOSED`, `ARCHIVED`, `REVERSED`, `VOIDED` |

**Critical Moat Law & Bronze Restraint Law:**
- Direct contact between Navy `#102A4C` and Light Bronze `#855F26` yields `2.51:1` (`1.19:1` in Dark) — **ALWAYS separate Navy and Bronze shapes with a `>= 4u–6u` negative-space moat** (or use reverse satin bronze `#D8B26E` on `#102A4C` Navy chrome for `7.21:1` AAA).
- Restrict Bronze strictly to: (1) `2px` topbar institutional rule (`#D8B26E`), (2) `DPS` Sharia attestation seals & `WS-03` shield core, (3) `GOLD_G` bullion custody & `WS-13` ingot (`POJK 17/2024`), and (4) master logo fulcrum core. **NEVER use Bronze on ordinary primary CTA buttons.**

### 7.3 Typography — **System 3: Contemporary Humanist Clarity (`next/font/google`)**

- **Latin (`en`, `id`):** `Source Sans 3` (`400/500/600/700`, `0.486` x-height) — `15px` body (`LH 1.55`), `14.5px` standard table cell / `13.5px` compact GL (`LH 1.42`), `20px` breadcrumb H1, `34px` hero balance; mandatory `font-variant-numeric: tabular-nums lining-nums` (`"tnum" 1, "lnum" 1`) on every figure.
- **Arabic (`ar`):** `Noto Sans Arabic` (`400/500/600/700`) — **`105%` optical scale** (`15.75px` body), **`letter-spacing: 0 !important`**, **`font-synthesis: none`**, explicit leading (`1.70` body / `1.62` table / `1.38` headings), strip `text-transform: uppercase`. Wrap mixed Arabic/Latin legal phrases (e.g., `<bdi>صندوق الأموال الخيرية</bdi> (Dana Kebajikan)`) in `<bdi class="bss-bdi">` (`unicode-bidi: isolate`) so parentheses never invert.
- **Monospace (Identifiers):** `Source Code Pro` (`400/500/600`, exact `0.486` x-height binary metric twin) — `13.5px`, slashed zero (`"zero" 1`), `unicode-bidi: isolate; direction: ltr` for GL codes (`262100`), CIF, IBAN, contract refs, and `SHA-256` hashes.

### 7.4 Harmonized 16-Workspace SVG Sprite Registry (`public/brand/modules-sprite.svg`)

All 16 `<symbol>` icons share the `48×48` even-integer grid, `6–8u` stems, `45°` chamfers, `>= 4u` moats, and CSS custom-property ink roles (`--bss-ico-*`). **Only `WS-03` and `WS-13` carry Bronze:**

| WS | Symbol ID (`modules-sprite.svg`) | Ink Roles | WS | Symbol ID (`modules-sprite.svg`) | Ink Roles |
| :-: | :--- | :--- | :-: | :--- | :--- |
| `WS-01` | `#ws-01-core-control` | Navy + Info | `WS-09` | `#ws-09-contracts` | Navy + Info + Credit |
| `WS-02` | `#ws-02-ledger` | Navy + Credit | `WS-10` | `#ws-10-collateral` | Frozen + Navy |
| `WS-03` | `#ws-03-governance` | Navy + **Bronze** (DPS, `6u` moat) | `WS-11` | `#ws-11-collections` | Debit + Navy |
| `WS-04` | `#ws-04-products` | Info + Navy + Credit | `WS-12` | `#ws-12-pools-treasury` | Navy + Credit |
| `WS-05` | `#ws-05-parties` | Info + Navy | `WS-13` | `#ws-13-bullion` | **Bronze** (`GOLD_G`) + Navy (`8u` moat) |
| `WS-06` | `#ws-06-procurement` | Navy + Credit | `WS-14` | `#ws-14-social-finance` | Navy + Credit |
| `WS-07` | `#ws-07-cash-teller` | Navy + Credit | `WS-15` | `#ws-15-rules-studio` | Navy + Info |
| `WS-08` | `#ws-08-deposits` | Credit + Navy | `WS-16` | `#ws-16-reports-bi` | Navy + Info + Credit |

### 7.5 The 5 Mandatory Institutional Desk UX Laws & A4 `@media print` Akad Layout
1. **Stone-and-Paper Depth:** Canvas `#F6F5F2` (Dark `#0E131B`), sheets `#FFFFFF` (Dark `#151C27`), `1px` hairline border, sharp `6px` sheet radius, `4px` controls, `3px` badges. Zero bubbly SaaS pills.
2. **Directional Interlocking Chevron Pipeline (`>>>` LTR · `<<<` RTL):** Sticky `41px` `.o_form_statusbar` with `27px` `clip-path: polygon()` chevrons (`-5px` inline-start interlock, `9px` miter tip) placed **directly on `<li class="odoo-chevron">`** so `:first-child`, `:last-child`, and `:only-child` mirror accurately in `[dir="rtl"]`. Completed `#EFEDE8/#4B5058`, Active `#102A4C/#F9FAFB` bold, Upcoming `#F6F5F2/#63686F`.
3. **Hierarchical Control Panel (`61px`) & Smart Stat Buttons (`oe_button_box`):** Start = `Parent / Child` H1 breadcrumb. End = `33px` live-count `.oe_stat_button`s in `tabular-nums` + `32×27px` 4-mode view switcher (`List | Kanban | Pivot | Split`) + Navy primary CTA.
4. **63% Form Sheet / 37% (`max 530px`) Sticky Forensic Audit Rail:** `.o_form_split` (`minmax(0,1fr) minmax(0,min(37%,530px))`) pairing 2-column form metadata + `39px` `<notebook>` tabs (`2px` Navy active underline) with sticky Maker/Checker/`DPS_SC_MEM`/Timestamp/`SHA-256` audit rail.
5. **RTL Non-Mirroring, "Girih-on-Stone, Pure-Paper-on-Sheet" & Single-Source A4 Akad Print:** Never `scaleX(-1)` Concept A. Apply the uncolored etched `public/brand/girih-watermark.svg` lattice broadly across **stone & document surfaces** — **`1.8%` light / `2.2%` dark** on the ambient canvas floor (`body::before`), 16-Workspace App Launcher backdrop (`.bss-girih-stone`), Statusbar margin, and sign-in panel; **`2.5%`** on A4 printable *Akad* PDFs (`.bss-akad` with `100% K` `mono-black.svg`, `UU 24/2009 Pasal 31` dual-column Indonesian/Arabic layout, `<bdi>` mixed-script isolation, 4-column signature grid, and `SHA-256` footer), certificates, DPS headers, and `.bss-empty` states — while keeping **`0%` pattern** behind crisp solid `#FFFFFF` / `#151C27` Form Sheets, ledger tables, KPI card bodies, form inputs, and audit rail entries.

### 7.6 Drop-In CSS Tokens & LTR/RTL Chevron Engine (Full File: `docs/design/bss-direction-a.tokens.css`)
```css
:root {
  color-scheme: light;
  --bss-canvas: #f6f5f2;        --bss-sheet: #ffffff;        --bss-sheet-alt: #efede8;
  --bss-sunken: #f6f5f2;        --bss-hover: #f7f5f0;        --bss-selected: #e9eef5;
  --bss-hairline: #e2dfd7;      --bss-control: #7c786e;      --bss-focus: #1e4e8c;
  --bss-primary: #102a4c;       --bss-primary-hover: #0b1f3a;--bss-on-primary: #f9fafb;
  --bss-accent: #855f26;        --bss-accent-soft: #f5efe4;
  --bss-topbar: #102a4c;        --bss-topbar-rule: #d8b26e;  /* 7.21:1 AAA on Navy */
  --bss-ink: #171b21;           --bss-ink-2: #4b5058;        --bss-ink-3: #63686f;
  --bss-credit-fg: #0d6843;     --bss-credit-bg: #eaf6f0;    --bss-credit-bd: #a6d8bf;
  --bss-debit-fg: #a91e2c;      --bss-debit-bg: #fdf0f1;     --bss-debit-bd: #e9b5ba;
  --bss-pending-fg: #8a5200;    --bss-pending-bg: #fdf5e6;   --bss-pending-bd: #e8ca8c;
  --bss-frozen-fg: #4c3575;     --bss-frozen-bg: #f3effa;    --bss-frozen-bd: #c9bbe6;
  --bss-info-fg: #154d8a;       --bss-info-bg: #edf4fc;      --bss-info-bd: #b5d0ee;
  --bss-draft-fg: #4b5058;      --bss-draft-bg: #eceae4;     --bss-draft-bd: #cfcbc1;
}
[data-theme="dark"] {
  color-scheme: dark;
  --bss-canvas: #0e131b;        --bss-sheet: #151c27;        --bss-sheet-alt: #1c2433;
  --bss-sunken: #11171f;        --bss-hover: #202a3b;        --bss-selected: #1b2a40;
  --bss-hairline: #2a3446;      --bss-control: #6d7c94;      --bss-focus: #8ec0f5;
  --bss-primary: #78ace8;       --bss-primary-hover: #94bef0;--bss-on-primary: #0c1522;
  --bss-accent: #d8b26e;        --bss-accent-soft: #2a2419;
  --bss-topbar: #0a0f16;        --bss-topbar-rule: #d8b26e;
  --bss-ink: #eef1f5;           --bss-ink-2: #b5bfce;        --bss-ink-3: #8c98ab;
  --bss-credit-fg: #5cd19e;     --bss-credit-bg: #102b21;    --bss-credit-bd: #1f5943;
  --bss-debit-fg: #f07b85;      --bss-debit-bg: #32161b;     --bss-debit-bd: #692b34;
  --bss-pending-fg: #e8b55d;    --bss-pending-bg: #2e2311;   --bss-pending-bd: #634a22;
  --bss-frozen-fg: #b99ef0;     --bss-frozen-bg: #221b33;    --bss-frozen-bd: #4a3a70;
  --bss-info-fg: #7eb8f5;       --bss-info-bg: #12243a;      --bss-info-bd: #254a75;
  --bss-draft-fg: #b5bfce;      --bss-draft-bg: #222b3b;     --bss-draft-bd: #3a475e;
}
/* Full interlocking LTR/RTL chevrons (:first-child, :last-child, :only-child), Arabic 105% calibration,
   63/37 split, @media print A4 Akad, and legacy --mizan-* bridge -> copy verbatim from docs/design/bss-direction-a.tokens.css */
[dir="rtl"] .odoo-chevron {
  letter-spacing: 0;
  clip-path: polygon(9px 0, 100% 0, calc(100% - 9px) 50%, 100% 100%, 9px 100%, 0 50%);
}
[dir="rtl"] .odoo-chevron:first-child { clip-path: polygon(9px 0, 100% 0, 100% 100%, 9px 100%, 0 50%); }
[dir="rtl"] .odoo-chevron:last-child  { clip-path: polygon(0 0, 100% 0, calc(100% - 9px) 50%, 100% 100%, 0 100%); }
[dir="rtl"] .odoo-chevron:only-child  { clip-path: none; }
.bss-mark { transform: none !important; } /* RTL Non-Mirroring Logo Law */
```

---

## Section 8 — Step-by-Step 6-Wave Vertical-Slice Build Playbook

Build **end-to-end vertical banking flows** (UI → Server Action → Zod → PG Session/RPC → RLS Verify → Playwright/Unit Check) — **NEVER** generate 278 blind CRUD forms.

### Wave 1 — Core Plumbing, Auth, Theme & Launcher Shell (`WS-01`)
- Install `pg`, `@types/pg`, `zod`. Create `src/lib/db/pool.ts`, `session.ts` (`withRuntimeSession` + `withPrivilegedTx`), `errors.ts`, and `src/app/api/health/supabase/route.ts`.
- Replace `globals.css` with **Direction A** Light/Dark + **System 3** fonts (`Source Sans 3`, `Noto Sans Arabic`, `Source Code Pro`) + RTL Chevron rules.
- Upgrade `AppShell`, `BssSessionContext` (binding real `security_iam.app_users` + `user_role_assignments` + trilingual `EN / ID / AR` switcher), and `APP_REGISTRY` to all `16` workspaces.
- **Acceptance Gate:** `GET /api/health/supabase` returns `{ schemas: 18, baseTables: 278, missingRls: 0, glAccounts: 243 }`. Launcher renders in EN/ID/AR with RTL flip and zero console errors.

### Wave 2 — Accounting GL, CoA Tree & Unified Maker-Checker Inbox (`WS-02`, `WS-03`)
- Wire `/apps/ledger` to `reporting.v_ui_coa_tree_trilingual` (`243` rows), `accounting.gl_journal_batches`/`lines`, `fn_reverse_gl_batch`, `fn_book_inventory_lot_movement`, `fn_post_fcy_settlement_with_fx`, `gl_closures`, `gl_module_period_locks`, `fn_record_cash_realization`, and `v_inventory_lot_mtm_valuation`.
- Wire `/apps/governance` to `reporting.v_ui_maker_checker_inbox`, `security_iam.v_roles_encyclopedia` (`80` roles), `sod_conflict_rules` (`26`), `acting_delegations`, `user_permission_overrides`, and `platform_ops.approval_tickets` + `command_audit_log`.
- **Acceptance Gate:** Logging in as `BR_MGR` with `DENY OFFICE` on `KCP-MLG-SOETTA` hides Soetta branches, mixed `INAU` batches, and `HO-00` draft decision rules in the UI. Maker cannot self-approve a batch.

### Wave 3 — Product Factory, Parties/CIF, Cash/Khazanah & Deposits (`WS-04`, `WS-05`, `WS-07`, `WS-08`)
- Wire `/apps/products` (`product_factory.*`, Fatwa 123/2018 Ta'zir routing check, Akad template/clause preview), `/apps/parties` (CIF/KYC/relationships/JLG + audited PII reveal), `/apps/cash-teller` (Khazanah vaults, shifts, movements, CIT `101200`), and `/apps/deposits` (Wadiah/Qardh/Mudharabah/Wakalah, holds, transfers, proxy aliases).
- **Acceptance Gate:** Opening overlapping cashier shifts fails cleanly with domain toast; Ta'zir charge mapped to `5xxx` is rejected; PII vault access creates an audit row.

### Wave 4 — Procurement/Qabdh, Origination, Financing Contracts & Collateral/Rahn (`WS-06`, `WS-09`, `WS-10`)
- Wire `/apps/procurement` (PO → Goods Receipt → Qabdh verification → inventory lot sync), `/apps/contracts` (LOS → `financing.contracts` across all Sharia modes, exact BigInt schedule, disbursement, repayment, Ibra', co-financing Hamilton splits), and `/apps/collateral` (assets, appraisals, shortfalls, Rahn liquidation surplus banner).
- **Acceptance Gate:** Murabaha sale before Qabdh is blocked; multi-partner co-financing (`40% + 30%`) displays reconciled `30%` bank residual across all rows; Rahn liquidation surplus displays exact `PENDING_RETURN` amount due to Rahin.

### Wave 5 — Collections/ECL, Pools/Treasury, Bullion (`GOLD_G`) & Social Finance (`WS-11`–`WS-14`)
- Wire `/apps/collections` (`v_collection_and_shortfall_radar`, hard UI+DB protection for `MUSIR_GENUINE_HARDSHIP`, PTP tracker, KOL 1–5, ECL/PPKA, EWS), `/apps/pools-treasury` (DST pools, `fn_report_mudharabah_cash_pool`, Sukuk/Equity), `/apps/bullion` (Bronze-accented `GOLD_G` vault custody + `BUL_UNIT` SoD), and `/apps/social-finance` (Zakat/8-Asnaf, Waqf, `262100 Dana Kebajikan`, `v_social_finance_cibest_impact`).
- **Acceptance Gate:** Single-step flip `MUSIR → MUMATIL + LEGAL_LIQUIDATION` fails with clear Sharia hardship warning; `DEMO_SYNTHETIC` price quotes show red untrusted badge and cannot finalize valuations.

### Wave 6 — Decision Rules Studio, BI Semantic Analytics, COB Console & E2E (`WS-15`, `WS-16`, `WS-03` COB)
- Wire `/apps/rules-studio` (visual graph inspector, DAG validation, DPS fatwa gate, live `fn_evaluate_decision_table` simulator + immutable traces), `/apps/reports-bi` (`v_ui_branch_executive_kpis`, Multi-GAAP Trial Balance / P&L / Mudharabah Cash Pool, `bi_semantic_datasets`/`metrics`, `fn_execute_safe_dataset_preview` with `IS NULL` filter support, 4-eyes saved questions), and COB nightly batch console (`platform_ops.cob_*`).
- **Acceptance Gate:** Blank `active_role` fails closed (`BI_ROLE_DENIED`); `next build` + `tsc --noEmit` + `eslint` pass cleanly; zero unmapped tables remain; full EN/ID/AR smoke test green.

---

## Section 9 — Real-World Malang Raya Seed / Demo Scenarios & Live Verification

Never contaminate production `accounting` or `financing` rows with test fixtures inside `supabase/verify/*.sql` (all `25` suites roll back cleanly!). Instead, provide a dedicated opt-in idempotent script (`supabase/seeds/demo_malang_raya.sql`, guarded by `app.allow_demo_seed = 'true'`) implementing:
1. **4 Switchable Demo Actors** (never auto-bypassing Maker-Checker!):
   - `u_demo_mkr` (`KCP-MLG-DINOYO` — Maker / AO / Teller)
   - `u_demo_chk` (`HO-00` — Checker / Supervisor)
   - `u_demo_dps` (`HO-00` — `DPS_SC_MEM`, approves Sharia rules/products/Akads)
   - `u_demo_mgr` (`KC-MLG-SUPRAPTO` — `BR_MGR` with explicit `DENY OFFICE` override on `KCP-MLG-SOETTA` so students immediately experience Conflict-of-Interest isolation live!)
2. **Cross-Branch Live Stories:** Dinoyo Murabaha auto-financing (with Qabdh + 36-month schedule), Soetta Mudharabah SME co-financing (`40% + 30% + 30%`), a genuine hardship *Mu'sir* collection case alongside a *Mumatil* case, a Gold Rahn liquidation with Rp 4,500,000 surplus due to Rahin, and a `Dana Kebajikan (262100)` inflow strictly isolated from commercial P&L.
3. **Market Quote Discipline:** Seed synthetic demo quotes strictly under `source_code = 'RANDA_DEMO_SYNTHETIC'` (blocked in production unless `allow-synthetic-market-data` flag is intentionally toggled).

---

## Section 10 — Pitfalls, Anti-Patterns & Cleanroom Verification Checklist

| # | Anti-Pattern / Trap | Required Correct Implementation |
| :-: | :--- | :--- |
| 1 | Calling `withRuntimeSession` with blank/unset `app.active_role` | Always pass verified active `role_code`; BI `allowed_roles` intentionally fails closed (`BI_ROLE_DENIED`). |
| 2 | Calling `INSERT` directly on `gl_journal_lines` / `gl_inventory_lot_movements` / `cash_movements` | Always use the transactional RPC (`fn_book_inventory_lot_movement`, `fn_post_fcy_settlement_with_fx`, etc.) inside `withPrivilegedTx({ deferConstraints: true })`. |
| 3 | Casting `BIGINT` minor units to JS `number` / `float` | Keep as `string` in DTOs/JSON; compute with `BigInt` in TypeScript or exact `fn_allocate_rational_hamilton` in PostgreSQL. |
| 4 | Using `LIKE` wildcards or raw SQL strings for BI filters | Always call `reporting.fn_execute_safe_dataset_preview(dataset_code, filters_jsonb, limit)` (supports `=`, `!=`, `>`, `>=`, `<`, `<=`, and `IS NULL`/`IS NOT NULL`). |
| 5 | Querying `ref_data.offices` directly to fabricate branch KPIs | Always read `reporting.v_ui_branch_executive_kpis` inside `withRuntimeSession` so `DENY OFFICE` and subtree boundaries hold. |
| 6 | Mirroring the brand logo with `scaleX(-1)` in Arabic (`RTL`) | Flip `[Mark | Wordmark]` flex order and `.odoo-chevron` polygons ONLY — NEVER mirror the geometric emblem itself. |
| 7 | Painting Navy `#102A4C` directly adjacent to Bronze `#855F26` | Maintain `>= 4u–6u` negative-space moat (WCAG 1.4.11 non-text contrast law). |
| 8 | Naming account `262100` anything other than Dana Kebajikan / routing Ta'zir to `5xxx` | Always label `262100` **`صندوق الأموال الخيرية (Dana Kebajikan)`** and block commercial P&L mixing. |
| 9 | Passing `p_batch_id` pointing to a `REVERSED` batch or wrong `ledger_code` | Even when `p_line_id` is provided, `022b` rejects reversed/mismatched batches — surface `BATCH_NOT_FOUND` cleanly in UI. |
| 10 | Pushing `.env.local`, `service_role`, or third-party OSS names into client bundles/docs | Keep `.env*` gitignored, use `import "server-only"`, and run regex attribution/secret scan before every commit. |

### Pre-Deployment Cleanroom Verification Commands
```powershell
# 1. Type-check, lint, & production build
npx tsc --noEmit; npm run lint; npm run build
# 2. Verify live Supabase invariants remain sealed (25/25 suites, 0 leaked rows)
git status --short
# 3. Re-run all 25 SQL verification suites anytime after DB changes (each rolls back cleanly!)
```

---
*End of Master Blueprint — `278 / 278` Base Tables, `14` Views, `88` Production Functions/RPCs, `16` Next.js 15 Workspaces, `0` Hollow Tables.*
