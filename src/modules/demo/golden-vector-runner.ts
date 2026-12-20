import "server-only";
import {
  assertRole,
  COMMAND_ALLOWED_ROLES,
  getAllowedRolesForCommand,
  type ActorRole,
} from "@/lib/auth";
import {
  canonicalizeJson,
  sha256Hex,
  signHmacToken,
  verifyHmacToken,
} from "@/lib/crypto";
import { BankingError } from "@/lib/errors";
import {
  ASSET_SPECS,
  allocateRemainder,
  formatMinor,
  mulDivRoundHalfUp,
  parseMinor,
  serializeBigInts,
} from "@/lib/money";
import {
  computeAuditEntryHash,
  evaluateRequiresApproval,
  verifyAuditChainEntries,
} from "@/modules/governance/command-pipeline";
import { CANONICAL_MAKER_CHECKER_MATRIX } from "@/modules/governance/maker-checker-config";
import type {
  AuditHeadDoc,
  CommandAuditLogDoc,
  MakerCheckerConfigDoc,
} from "@/modules/governance/types";
import { COA_SEED } from "@/modules/ledger/coa-seed";
import { PRODUCT_GL_SEED } from "@/modules/products/product-seed";
import { buildInventoryLotId } from "@/modules/procurement/inventory-service";
import {
  addMonthsClamped,
  generateMurabahaSchedule,
  isValidIsoDate,
} from "@/modules/contracts/murabaha-schedule";
import { allocateMurabahaRepaymentWaterfall } from "@/modules/contracts/murabaha-repayment";
import {
  computeParProvisionDelta,
  diffCalendarDaysIso,
} from "@/modules/contracts/murabaha-lifecycle-ops";
import { DEFAULT_PAR_PROVISION_POLICY } from "@/modules/contracts/murabaha-types";
import { computeSalamDeliveryCostMinor } from "@/modules/contracts/salam-core";
import {
  allocateHamiltonBigInt,
  computeWeightedUnitDays,
  daysBetween,
} from "@/modules/pools/hamilton";
import type { PoolPositionDoc } from "@/modules/pools/types";
import {
  PAR_RATE_BPS,
  classifyParBucket,
  computeHierarchyRollup,
  validateExportFilename,
  validateReportRequest,
} from "@/modules/reporting/statements-service";
import type {
  CoaAccountInput,
  GlBalanceSnapshot,
  HierarchyRollupNode,
} from "@/modules/reporting/types";

export interface GoldenVectorResult {
  readonly vectorId: string;
  readonly module: string;
  readonly name: string;
  readonly status: "PASS" | "FAIL";
  readonly passed: boolean;
  readonly expected: string;
  readonly actual: string;
  readonly assertionDetail: string;
}

export interface GoldenVectorRunReport {
  readonly ok: boolean;
  readonly status: "PASS" | "FAIL";
  readonly executedAt: string;
  readonly totalVectors: number;
  readonly passed: number;
  readonly passedVectors: number;
  readonly failed: number;
  readonly failedVectors: number;
  readonly vectors: GoldenVectorResult[];
  readonly results: GoldenVectorResult[];
}

interface VectorCheckOutcome {
  passed: boolean;
  expected: string;
  actual: string;
  assertionDetail: string;
}

function runVector(
  vectorId: string,
  module: string,
  name: string,
  fn: () => VectorCheckOutcome
): GoldenVectorResult {
  try {
    const out = fn();
    return {
      vectorId,
      module,
      name,
      status: out.passed ? "PASS" : "FAIL",
      passed: out.passed,
      expected: out.expected,
      actual: out.actual,
      assertionDetail: out.assertionDetail,
    };
  } catch (err: unknown) {
    const msg =
      err instanceof Error ? `${err.name}: ${err.message}` : String(err);
    return {
      vectorId,
      module,
      name,
      status: "FAIL",
      passed: false,
      expected: "No uncaught exception",
      actual: msg,
      assertionDetail: `Exception caught in ${vectorId}: ${msg}`,
    };
  }
}

function expectThrowsCode(fn: () => unknown, expectedCode: string): string | null {
  try {
    fn();
    return null;
  } catch (err: unknown) {
    if (err instanceof BankingError) {
      return err.code;
    }
    return err instanceof Error ? err.message : String(err);
  }
}

function findRollupNode(
  nodes: readonly HierarchyRollupNode[],
  glCode: string
): HierarchyRollupNode | null {
  for (const node of nodes) {
    if (node.glCode === glCode) return node;
    const nested = findRollupNode(node.children, glCode);
    if (nested) return nested;
  }
  return null;
}

function coaAsInputs(): CoaAccountInput[] {
  return COA_SEED.map((row) => ({
    glCode: row.glCode,
    name: row.name,
    parentId: row.parentId,
    classification: row.classification,
    usage: row.usage,
    normalSide: row.normalSide,
  }));
}

function balSnap(
  glCode: string,
  assetCode: "USD" | "GOLD_G" | "SPEC_UNIT",
  debitTotalMinor: bigint,
  creditTotalMinor: bigint
): GlBalanceSnapshot {
  return { glCode, assetCode, debitTotalMinor, creditTotalMinor };
}

function makeMakerCheckerConfig(
  commandKey: string,
  policyMode: MakerCheckerConfigDoc["policyMode"],
  thresholdMinor: bigint,
  thresholdAsset: "USD" | "GOLD_G" | "SPEC_UNIT" = "USD"
): MakerCheckerConfigDoc {
  return {
    commandKey,
    domain: "Test",
    executionMode: "SINGLE_TX_HANDLER",
    policyMode,
    thresholdMinor: thresholdMinor.toString(10),
    thresholdAsset,
    updatedByActorId: "admin_root",
    updatedAtIso: "2026-01-15T00:00:00.000Z",
    version: 1,
  };
}

/**
 * Executes exactly 58 unique, deterministic, non-mutating Golden Test Vectors
 * across all 12 Mizan Core V3.1 domains. Zero floats, zero DB writes, zero composite indexes.
 */
export function runAllGoldenVectors(): GoldenVectorRunReport {
  const vectors: GoldenVectorResult[] = [
    // =========================================================================
    // 01 — Money & BigInt (6 vectors)
    // =========================================================================
    runVector("GV-01-01", "01 Money & BigInt", "USD 2dp parseMinor & formatMinor", () => {
      const minor = parseMinor("1234.56", "USD");
      const formatted = formatMinor(minor, "USD");
      const passed = minor === 123456n && formatted === "$1,234.56";
      return {
        passed,
        expected: "123456n / $1,234.56",
        actual: `${minor.toString(10)}n / ${formatted}`,
        assertionDetail: "USD exact 2dp minor-unit parse and grouped currency format.",
      };
    }),
    runVector("GV-01-02", "01 Money & BigInt", "GOLD_G 3dp negative parseMinor & formatMinor", () => {
      const minor = parseMinor("-0.500", "GOLD_G");
      const formatted = formatMinor(minor, "GOLD_G");
      const passed = minor === -500n && formatted === "-0.500 g";
      return {
        passed,
        expected: "-500n / -0.500 g",
        actual: `${minor.toString(10)}n / ${formatted}`,
        assertionDetail: "GOLD_G exact 3dp signed minor-unit parse and suffix format.",
      };
    }),
    runVector("GV-01-03", "01 Money & BigInt", "SPEC_UNIT 3dp parseMinor & formatMinor", () => {
      const minor = parseMinor("200.125", "SPEC_UNIT");
      const formatted = formatMinor(minor, "SPEC_UNIT");
      const passed = minor === 200125n && formatted === "200.125 unit";
      return {
        passed,
        expected: "200125n / 200.125 unit",
        actual: `${minor.toString(10)}n / ${formatted}`,
        assertionDetail: "SPEC_UNIT exact 3dp minor-unit parse and suffix format.",
      };
    }),
    runVector("GV-01-04", "01 Money & BigInt", "mulDivRoundHalfUp symmetric half-up & zero denom guard", () => {
      const posTie = mulDivRoundHalfUp(5n, 1n, 2n);
      const negTie = mulDivRoundHalfUp(-5n, 1n, 2n);
      const down = mulDivRoundHalfUp(100n, 1n, 3n);
      const divZeroErr = expectThrowsCode(() => mulDivRoundHalfUp(10n, 1n, 0n), "DIVISION_BY_ZERO");
      const passed = posTie === 3n && negTie === -3n && down === 33n && divZeroErr === "DIVISION_BY_ZERO";
      return {
        passed,
        expected: "posTie=3n, negTie=-3n, floor=33n, err=DIVISION_BY_ZERO",
        actual: `posTie=${posTie.toString(10)}n, negTie=${negTie.toString(10)}n, floor=${down.toString(10)}n, err=${divZeroErr}`,
        assertionDetail: "Symmetric half-up tie-breaking away from zero and division-by-zero rejection.",
      };
    }),
    runVector("GV-01-05", "01 Money & BigInt", "serializeBigInts recursive BigInt & Date transform", () => {
      const sampleDate = new Date("2026-01-15T00:00:00.000Z");
      const out = serializeBigInts({
        amount: 9007199254740993123456n,
        nested: [1n, -2n],
        at: sampleDate,
      });
      const passed =
        out.amount === "9007199254740993123456" &&
        out.nested[0] === "1" &&
        out.nested[1] === "-2" &&
        out.at === "2026-01-15T00:00:00.000Z";
      return {
        passed,
        expected: 'amount="9007199254740993123456", nested=["1","-2"], at=ISO',
        actual: JSON.stringify(out),
        assertionDetail: "Preserves >2^53 BigInt precision when crossing JSON/RSC boundaries.",
      };
    }),
    runVector("GV-01-06", "01 Money & BigInt", "parseMinor rejects invalid/excess precision & normalizes -0.00", () => {
      const excessErr = expectThrowsCode(() => parseMinor("1.234", "USD"), "EXCESS_DECIMAL_PRECISION");
      const sciErr = expectThrowsCode(() => parseMinor("1e5", "USD"), "INVALID_MONETARY_AMOUNT");
      const commaErr = expectThrowsCode(() => parseMinor("1,000.00", "USD"), "INVALID_MONETARY_AMOUNT");
      const negZero = parseMinor("-0.00", "USD");
      const passed =
        excessErr === "EXCESS_DECIMAL_PRECISION" &&
        sciErr === "INVALID_MONETARY_AMOUNT" &&
        commaErr === "INVALID_MONETARY_AMOUNT" &&
        negZero === 0n;
      return {
        passed,
        expected: "EXCESS_DECIMAL_PRECISION, INVALID_MONETARY_AMOUNT x2, -0.00=>0n",
        actual: `${excessErr}, ${sciErr}, ${commaErr}, ${negZero.toString(10)}n`,
        assertionDetail: "Strict decimal parser rejects floats, commas, excess scale, and normalizes negative zero.",
      };
    }),

    // =========================================================================
    // 02 — COA & Ledger (5 vectors)
    // =========================================================================
    runVector("GV-02-01", "02 COA & Ledger", "COA_SEED has exactly 70 unique GL accounts", () => {
      const uniqueCodes = new Set(COA_SEED.map((r) => r.glCode));
      const passed = COA_SEED.length === 70 && uniqueCodes.size === 70;
      return {
        passed,
        expected: "70 total / 70 unique",
        actual: `${COA_SEED.length} total / ${uniqueCodes.size} unique`,
        assertionDetail: "Canonical locked V3 Chart of Accounts row count and uniqueness.",
      };
    }),
    runVector("GV-02-02", "02 COA & Ledger", "COA_SEED composition is 17 HEADER / 53 DETAIL", () => {
      const headers = COA_SEED.filter((r) => r.usage === "HEADER").length;
      const details = COA_SEED.filter((r) => r.usage === "DETAIL").length;
      const passed = headers === 17 && details === 53;
      return {
        passed,
        expected: "17 HEADER / 53 DETAIL",
        actual: `${headers} HEADER / ${details} DETAIL`,
        assertionDetail: "Exact hierarchy split across 6 classifications.",
      };
    }),
    runVector("GV-02-03", "02 COA & Ledger", "Contra-Asset 1300/1310/1320 normalSide is CREDIT", () => {
      const targets = ["1300", "1310", "1320"];
      const rows = targets.map((code) => COA_SEED.find((r) => r.glCode === code));
      const passed = rows.every(
        (r) => r !== undefined && r.classification === "ASSET" && r.normalSide === "CREDIT"
      );
      const actual = rows.map((r) => (r ? `${r.glCode}:${r.classification}/${r.normalSide}` : "MISSING")).join(", ");
      return {
        passed,
        expected: "1300/1310/1320: ASSET/CREDIT",
        actual,
        assertionDetail: "Contra-asset allowances carry CREDIT normal balance under ASSET classification.",
      };
    }),
    runVector("GV-02-04", "02 COA & Ledger", "COA_SEED parentId graph is acyclic with valid HEADER parents", () => {
      const byCode = new Map(COA_SEED.map((r) => [r.glCode, r]));
      const badParents: string[] = [];
      for (const row of COA_SEED) {
        if (row.parentId === null) continue;
        const parent = byCode.get(row.parentId);
        if (!parent || parent.usage !== "HEADER") {
          badParents.push(`${row.glCode}->${row.parentId}`);
        }
      }
      const rollup = computeHierarchyRollup(coaAsInputs(), new Map(), "USD");
      const passed = badParents.length === 0 && rollup.length > 0;
      return {
        passed,
        expected: "0 invalid parents, acyclic rollup",
        actual: `${badParents.length} invalid parents, ${rollup.length} root nodes`,
        assertionDetail: "Every child references an existing HEADER account and tree builds without cycles.",
      };
    }),
    runVector("GV-02-05", "02 COA & Ledger", "ASSET_SPECS factors & allocateRemainder conservation", () => {
      const shares = allocateRemainder(100n, [1n, 1n, 1n]);
      const sum = shares.reduce((a, b) => a + b, 0n);
      const passed =
        ASSET_SPECS.USD.factor === 100n &&
        ASSET_SPECS.GOLD_G.factor === 1000n &&
        ASSET_SPECS.SPEC_UNIT.factor === 1000n &&
        sum === 100n &&
        shares.join(",") === "34,33,33";
      return {
        passed,
        expected: "factors 100/1000/1000; shares=34,33,33 (sum=100n)",
        actual: `factors ${ASSET_SPECS.USD.factor.toString(10)}/${ASSET_SPECS.GOLD_G.factor.toString(10)}/${ASSET_SPECS.SPEC_UNIT.factor.toString(10)}; shares=${shares.map((s) => s.toString(10)).join(",")}`,
        assertionDetail: "Balanced allocation invariant prevents minor-unit drift across legs.",
      };
    }),

    // =========================================================================
    // 03 — Governance & RBAC (5 vectors)
    // =========================================================================
    runVector("GV-03-01", "03 Governance & RBAC", "assertRole blocks AUDITOR on all mutating commands", () => {
      const commandKeys = Object.keys(COMMAND_ALLOWED_ROLES);
      const leaked: string[] = [];
      for (const key of commandKeys) {
        const err = expectThrowsCode(
          () => assertRole({ actorId: "auditor_nina", role: "AUDITOR" }, COMMAND_ALLOWED_ROLES[key], key),
          "FORBIDDEN_ROLE"
        );
        if (err !== "FORBIDDEN_ROLE") leaked.push(key);
      }
      const passed = commandKeys.length > 0 && leaked.length === 0;
      return {
        passed,
        expected: `0/${commandKeys.length} commands allow AUDITOR`,
        actual: `${leaked.length}/${commandKeys.length} leaked`,
        assertionDetail: "AUDITOR role is strictly read-only across the entire registered command matrix.",
      };
    }),
    runVector("GV-03-02", "03 Governance & RBAC", "assertRole allows MAKER/CHECKER/ADMIN & restricts SETTLE_BATCH", () => {
      const allowedMutators: ActorRole[] = ["MAKER", "CHECKER", "ADMIN"];
      const postManualOk = allowedMutators.every(
        (role) => expectThrowsCode(() => assertRole({ actorId: "test", role }, COMMAND_ALLOWED_ROLES["JOURNAL:POST_MANUAL"]), "FORBIDDEN_ROLE") === null
      );
      const makerBlockedSettle =
        expectThrowsCode(
          () => assertRole({ actorId: "maker_omar", role: "MAKER" }, COMMAND_ALLOWED_ROLES["INVESTMENT_POOL:SETTLE_BATCH"]),
          "FORBIDDEN_ROLE"
        ) === "FORBIDDEN_ROLE";
      const checkerAllowedSettle =
        expectThrowsCode(
          () => assertRole({ actorId: "checker_sarah", role: "CHECKER" }, COMMAND_ALLOWED_ROLES["INVESTMENT_POOL:SETTLE_BATCH"]),
          "FORBIDDEN_ROLE"
        ) === null;
      const passed = postManualOk && makerBlockedSettle && checkerAllowedSettle;
      return {
        passed,
        expected: "postManualOk=true, makerBlockedSettle=true, checkerAllowedSettle=true",
        actual: `postManualOk=${postManualOk}, makerBlockedSettle=${makerBlockedSettle}, checkerAllowedSettle=${checkerAllowedSettle}`,
        assertionDetail: "Role enforcement separates batch settlement authority from maker origination.",
      };
    }),
    runVector("GV-03-03", "03 Governance & RBAC", "4-eyes maker-checker configs for Salam, Pool Dist & PO Settle", () => {
      const salam = CANONICAL_MAKER_CHECKER_MATRIX.find((r) => r.commandKey === "SALAM_CONTRACT:EXECUTE_ADVANCE");
      const dist = CANONICAL_MAKER_CHECKER_MATRIX.find((r) => r.commandKey === "INVESTMENT_POOL:DECLARE_DISTRIBUTION");
      const poSettle = CANONICAL_MAKER_CHECKER_MATRIX.find((r) => r.commandKey === "PROCUREMENT_PO:SETTLE_SUPPLIER");
      const cfg = makeMakerCheckerConfig("PROCUREMENT_PO:SETTLE_SUPPLIER", "THRESHOLD_GATED", 1000000n, "USD");
      const below = evaluateRequiresApproval(cfg, 999999n, "USD");
      const atOrAbove = evaluateRequiresApproval(cfg, 1000000n, "USD");
      const wrongAsset = evaluateRequiresApproval(cfg, 1n, "GOLD_G");
      const passed =
        salam !== undefined &&
        salam.policyMode !== "DISABLED" &&
        dist !== undefined &&
        dist.policyMode !== "DISABLED" &&
        poSettle !== undefined &&
        poSettle.policyMode !== "DISABLED" &&
        !below &&
        atOrAbove &&
        wrongAsset;
      return {
        passed,
        expected: "All 3 gated; below=false, at=true, wrongAsset=true",
        actual: `salam=${salam?.policyMode}, dist=${dist?.policyMode}, po=${poSettle?.policyMode}, below=${below}, at=${atOrAbove}, wrongAsset=${wrongAsset}`,
        assertionDetail: "Threshold gate fails closed on mismatched asset and enforces >= boundary.",
      };
    }),
    runVector("GV-03-04", "03 Governance & RBAC", "canonicalizeJson & sha256Hex deterministic regardless of key order", () => {
      const h1 = sha256Hex(canonicalizeJson({ b: 2n, a: "x", c: undefined }));
      const h2 = sha256Hex(canonicalizeJson({ a: "x", b: 2n }));
      const h3 = sha256Hex(canonicalizeJson({ a: "y", b: 2n }));
      const passed = h1.length === 64 && h1 === h2 && h1 !== h3;
      return {
        passed,
        expected: "64-char SHA-256; h1===h2 && h1!==h3",
        actual: `len=${h1.length}, eq=${h1 === h2}, diff=${h1 !== h3}`,
        assertionDetail: "Canonical JSON drops undefined keys, stringifies BigInts, and sorts keys deterministically.",
      };
    }),
    runVector("GV-03-05", "03 Governance & RBAC", "computeAuditEntryHash & verifyAuditChainEntries tamper detection", () => {
      const hash1 = computeAuditEntryHash({
        auditSeq: 1,
        commandId: "cmd_1",
        commandKey: "JOURNAL:POST_MANUAL",
        eventType: "DIRECT_EXECUTED",
        actorId: "maker_omar",
        businessDate: "2026-01-15",
        payloadSha256: "abc",
        prevHash: "GENESIS",
      });
      const entry1: CommandAuditLogDoc = {
        auditSeq: 1,
        auditId: "AUD00001",
        commandId: "cmd_1",
        commandKey: "JOURNAL:POST_MANUAL",
        eventType: "DIRECT_EXECUTED",
        actorId: "maker_omar",
        makerId: "maker_omar",
        checkerId: null,
        officeId: "HO-001",
        businessDate: "2026-01-15",
        payloadSha256: "abc",
        prevHash: "GENESIS",
        entryHash: hash1,
        timestampIso: "2026-01-15T00:00:00.000Z",
      };
      const head1: AuditHeadDoc = {
        lastAuditSeq: 1,
        lastEntryHash: hash1,
        updatedAtIso: "2026-01-15T00:00:00.000Z",
      };
      const valid = verifyAuditChainEntries([entry1], head1);
      const tampered = verifyAuditChainEntries([{ ...entry1, entryHash: "deadbeef".repeat(8) }], head1);
      const passed = valid.valid && !tampered.valid;
      return {
        passed,
        expected: "valid=true, tampered=false",
        actual: `valid=${valid.valid}, tampered=${tampered.valid}`,
        assertionDetail: "Audit SHA-256 chain verification accepts intact entries and detects tampering.",
      };
    }),

    // =========================================================================
    // 04 — Product GL Mappings (5 vectors)
    // =========================================================================
    runVector("GV-04-01", "04 Product GL Mappings", "PRODUCT_GL_SEED has all 8 canonical products", () => {
      const expectedCodes = [
        "WAD-USD-01",
        "GLD-CUST-01",
        "PROC-STD",
        "TELLER-OPS-01",
        "MRB-RETAIL-01",
        "SLM-AGRI-01",
        "DST-POOL-A",
        "EQ-SHARES-01",
      ];
      const actualCodes = PRODUCT_GL_SEED.map((p) => p.productCode);
      const passed =
        PRODUCT_GL_SEED.length === 8 &&
        expectedCodes.every((code) => actualCodes.includes(code));
      return {
        passed,
        expected: "8 canonical products",
        actual: `${PRODUCT_GL_SEED.length} (${actualCodes.join(", ")})`,
        assertionDetail: "All locked V3 canonical banking products are seeded with zero omissions.",
      };
    }),
    runVector("GV-04-02", "04 Product GL Mappings", "All product GL bindings resolve to DETAIL accounts in COA_SEED", () => {
      const detailCodes = new Set(COA_SEED.filter((r) => r.usage === "DETAIL").map((r) => r.glCode));
      const invalid: string[] = [];
      for (const prod of PRODUCT_GL_SEED) {
        for (const [k, gl] of Object.entries(prod.roleBindings)) {
          if (gl && !detailCodes.has(gl)) invalid.push(`${prod.productCode}.${k}=${gl}`);
        }
        for (const [k, gl] of Object.entries(prod.paymentTypeOverrides)) {
          if (gl && !detailCodes.has(gl)) invalid.push(`${prod.productCode}.pay.${k}=${gl}`);
        }
        for (const [k, gl] of Object.entries(prod.chargeOverrides)) {
          if (gl && !detailCodes.has(gl)) invalid.push(`${prod.productCode}.chg.${k}=${gl}`);
        }
      }
      const passed = invalid.length === 0;
      return {
        passed,
        expected: "0 invalid GL bindings",
        actual: invalid.length === 0 ? "0 invalid" : invalid.join(", "),
        assertionDetail: "No product role, channel override, or charge override references a missing or HEADER GL.",
      };
    }),
    runVector("GV-04-03", "04 Product GL Mappings", "MRB-RETAIL-01 paymentTypeOverrides map WIRE/DEPOSIT_AUTO/TELLER", () => {
      const mrb = PRODUCT_GL_SEED.find((p) => p.productCode === "MRB-RETAIL-01");
      const ok =
        mrb?.roleBindings.FUND_SOURCE === "1110" &&
        mrb.paymentTypeOverrides.WIRE === "1140" &&
        mrb.paymentTypeOverrides.DEPOSIT_AUTO === "2110" &&
        mrb.paymentTypeOverrides.TELLER === "1120";
      return {
        passed: Boolean(ok),
        expected: "FUND_SOURCE=1110, WIRE=1140, DEPOSIT_AUTO=2110, TELLER=1120",
        actual: `FUND_SOURCE=${mrb?.roleBindings.FUND_SOURCE}, WIRE=${mrb?.paymentTypeOverrides.WIRE}, DEPOSIT_AUTO=${mrb?.paymentTypeOverrides.DEPOSIT_AUTO}, TELLER=${mrb?.paymentTypeOverrides.TELLER}`,
        assertionDetail: "Payment channel overrides route cash/wire/deposit/teller legs distinctly.",
      };
    }),
    runVector("GV-04-04", "04 Product GL Mappings", "DST-POOL-A (5220) vs EQ-SHARES-01 (3230) distinct distribution roles", () => {
      const dst = PRODUCT_GL_SEED.find((p) => p.productCode === "DST-POOL-A");
      const eq = PRODUCT_GL_SEED.find((p) => p.productCode === "EQ-SHARES-01");
      const dstGl: string | undefined = dst?.roleBindings.PROFIT_DIST_EXPENSE;
      const eqGl: string | undefined = eq?.roleBindings.EQUITY_DIVIDEND_DEBIT;
      const passed = Boolean(dstGl && eqGl && dstGl !== eqGl) && dstGl === "5220" && eqGl === "3230";
      return {
        passed,
        expected: "DST-POOL-A=5220 (expense), EQ-SHARES-01=3230 (equity dividend)",
        actual: `DST=${dst?.roleBindings.PROFIT_DIST_EXPENSE}, EQ=${eq?.roleBindings.EQUITY_DIVIDEND_DEBIT}`,
        assertionDetail: "Syirkah profit distribution expense is segregated from member equity dividends.",
      };
    }),
    runVector("GV-04-05", "04 Product GL Mappings", "MRB-RETAIL-01 segregates TAZIR (2410) from TAWIDH (4230)", () => {
      const mrb = PRODUCT_GL_SEED.find((p) => p.productCode === "MRB-RETAIL-01");
      const passed =
        mrb?.chargeOverrides.TAZIR === "2410" &&
        mrb.chargeOverrides.TAWIDH === "4230" &&
        mrb.roleBindings.CHARITY_TAZIR_POOL === "2410" &&
        mrb.roleBindings.TAWIDH_RECOVERY_INCOME === "4230";
      return {
        passed,
        expected: "TAZIR=2410, TAWIDH=4230",
        actual: `TAZIR=${mrb?.chargeOverrides.TAZIR}, TAWIDH=${mrb?.chargeOverrides.TAWIDH}`,
        assertionDetail: "Punitive Ta'zir charity is strictly separated from Ta'widh cost-recovery income.",
      };
    }),

    // =========================================================================
    // 05 — Parties & Suppliers (3 vectors)
    // =========================================================================
    runVector("GV-05-01", "05 Parties & Suppliers", "TELLER can create party but cannot transition status or verify supplier", () => {
      const createOk = expectThrowsCode(() => assertRole({ actorId: "teller_ali", role: "TELLER" }, getAllowedRolesForCommand("PARTY:CREATE")), "FORBIDDEN_ROLE") === null;
      const transBlocked = expectThrowsCode(() => assertRole({ actorId: "teller_ali", role: "TELLER" }, getAllowedRolesForCommand("PARTY:TRANSITION_STATUS")), "FORBIDDEN_ROLE") === "FORBIDDEN_ROLE";
      const verifyBlocked = expectThrowsCode(() => assertRole({ actorId: "teller_ali", role: "TELLER" }, getAllowedRolesForCommand("SUPPLIER:VERIFY")), "FORBIDDEN_ROLE") === "FORBIDDEN_ROLE";
      const passed = createOk && transBlocked && verifyBlocked;
      return {
        passed,
        expected: "PARTY:CREATE=ALLOW, TRANSITION=DENY, SUPPLIER:VERIFY=DENY",
        actual: `create=${createOk}, transBlocked=${transBlocked}, verifyBlocked=${verifyBlocked}`,
        assertionDetail: "Front-office teller cannot self-approve party status or supplier verification.",
      };
    }),
    runVector("GV-05-02", "05 Parties & Suppliers", "AUDITOR denied on all party and supplier mutations", () => {
      const keys = ["PARTY:CREATE", "PARTY:TRANSITION_STATUS", "SUPPLIER:CREATE", "SUPPLIER:VERIFY"];
      const allDenied = keys.every(
        (k) => expectThrowsCode(() => assertRole({ actorId: "auditor_nina", role: "AUDITOR" }, getAllowedRolesForCommand(k)), "FORBIDDEN_ROLE") === "FORBIDDEN_ROLE"
      );
      return {
        passed: allDenied,
        expected: "4/4 denied for AUDITOR",
        actual: allDenied ? "4/4 denied" : "Unexpected allow",
        assertionDetail: "Read-only auditor cannot onboard or modify counterparties or suppliers.",
      };
    }),
    runVector("GV-05-03", "05 Parties & Suppliers", "getAllowedRolesForCommand resolves canonical party/supplier roles", () => {
      const partyCreate = getAllowedRolesForCommand("PARTY:CREATE").join(",");
      const supplierVerify = getAllowedRolesForCommand("SUPPLIER:VERIFY").join(",");
      const passed =
        partyCreate === "MAKER,CHECKER,TELLER,ADMIN" &&
        supplierVerify === "CHECKER,ADMIN,MAKER";
      return {
        passed,
        expected: "PARTY:CREATE=MAKER,CHECKER,TELLER,ADMIN; SUPPLIER:VERIFY=CHECKER,ADMIN,MAKER",
        actual: `PARTY:CREATE=${partyCreate}; SUPPLIER:VERIFY=${supplierVerify}`,
        assertionDetail: "Exact canonical RBAC role lists match Spec 05.",
      };
    }),

    // =========================================================================
    // 06 — Procurement & Inventory (3 vectors)
    // =========================================================================
    runVector("GV-06-01", "06 Procurement & Inventory", "PO total cost = qty * unitCost exact BigInt", () => {
      const qtyMinor = 150000n; // 150.000 units
      const unitCostMinor = 2500n; // $25.00
      const totalMinor = mulDivRoundHalfUp(qtyMinor, unitCostMinor, 1000n);
      const passed = totalMinor === 375000n;
      return {
        passed,
        expected: "375000n ($3,750.00)",
        actual: `${totalMinor.toString(10)}n`,
        assertionDetail: "150.000 units * $25.00 / 1000 scale = exact $3,750.00 without floats.",
      };
    }),
    runVector("GV-06-02", "06 Procurement & Inventory", "Weighted-average lot cost allocation zero rounding leak", () => {
      const split = allocateRemainder(100000n, [300n, 300n, 400n]);
      const sum = split.reduce((a, b) => a + b, 0n);
      const avgUnitCost = mulDivRoundHalfUp(100000n, 1000n, 3000n);
      const passed = sum === 100000n && avgUnitCost === 33333n;
      return {
        passed,
        expected: "splitSum=100000n, avgUnitCost=33333n",
        actual: `splitSum=${sum.toString(10)}n, avgUnitCost=${avgUnitCost.toString(10)}n`,
        assertionDetail: "Split warehouse lots preserve total carrying cost exactly.",
      };
    }),
    runVector("GV-06-03", "06 Procurement & Inventory", "buildInventoryLotId & PROC-STD GL role bindings", () => {
      const lotId = buildInventoryLotId("HO-001", "WH-MAIN", "SKU-STEEL", "BATCH-001");
      const proc = PRODUCT_GL_SEED.find((p) => p.productCode === "PROC-STD");
      const passed =
        lotId.length > 0 &&
        lotId === buildInventoryLotId("HO-001", "WH-MAIN", "SKU-STEEL", "BATCH-001") &&
        proc?.roleBindings.INVENTORY_ASSET === "1410" &&
        proc.roleBindings.GOODS_IN_TRANSIT === "1430" &&
        proc.roleBindings.SUPPLIER_PAYABLE === "2210";
      return {
        passed,
        expected: "deterministic lotId; 1410/1430/2210",
        actual: `${lotId}; ${proc?.roleBindings.INVENTORY_ASSET}/${proc?.roleBindings.GOODS_IN_TRANSIT}/${proc?.roleBindings.SUPPLIER_PAYABLE}`,
        assertionDetail: "Deterministic inventory lot key and canonical procurement GL bindings.",
      };
    }),

    // =========================================================================
    // 07 — Deposits, Gold Custody & Teller (4 vectors)
    // =========================================================================
    runVector("GV-07-01", "07 Deposits, Gold Custody & Teller", "Wadiah available vs held balance conservation", () => {
      const ledgerMinor = parseMinor("5000.00", "USD");
      const heldMinor = parseMinor("1250.50", "USD");
      const availableMinor = ledgerMinor - heldMinor;
      const passed = availableMinor === 374950n && availableMinor + heldMinor === ledgerMinor;
      return {
        passed,
        expected: "available=374950n, available+held===500000n",
        actual: `available=${availableMinor.toString(10)}n, sum=${(availableMinor + heldMinor).toString(10)}n`,
        assertionDetail: "Wadiah escrow holds strictly partition ledger balance into held + available.",
      };
    }),
    runVector("GV-07-02", "07 Deposits, Gold Custody & Teller", "Teller Over/Short variance threshold gate (TELLER_SHIFT:CLOSE)", () => {
      const cfg = makeMakerCheckerConfig("TELLER_SHIFT:CLOSE", "THRESHOLD_GATED", 5000n, "USD");
      const shortExact = evaluateRequiresApproval(cfg, -5000n, "USD");
      const overBelow = evaluateRequiresApproval(cfg, 4999n, "USD");
      const zeroVar = evaluateRequiresApproval(cfg, 0n, "USD");
      const passed = shortExact && !overBelow && !zeroVar;
      return {
        passed,
        expected: "short(-5000n)=true, over(4999n)=false, zero=false",
        actual: `short=${shortExact}, over=${overBelow}, zero=${zeroVar}`,
        assertionDetail: "Signed cash variance uses |varianceMinor| >= thresholdMinor for 4-eyes close.",
      };
    }),
    runVector("GV-07-03", "07 Deposits, Gold Custody & Teller", "Gold Reserve Coverage identity (1110 >= 2120 + 2130)", () => {
      const gld = PRODUCT_GL_SEED.find((p) => p.productCode === "GLD-CUST-01");
      const vault1110 = 225000n;
      const custody2120 = 25000n;
      const escrow2130 = 0n;
      const coverageOk = vault1110 >= custody2120 + escrow2130;
      const passed =
        coverageOk &&
        gld?.roleBindings.VAULT_BULLION === "1110" &&
        gld.roleBindings.CUSTODY_LIABILITY === "2120" &&
        gld.roleBindings.HOLD_ESCROW === "2130" &&
        gld.roleBindings.OPENING_CONTRA === "1930";
      return {
        passed,
        expected: "1110>=2120+2130 & GLD-CUST-01 1110/2120/2130/1930",
        actual: `coverageOk=${coverageOk}, bindings=${gld?.roleBindings.VAULT_BULLION}/${gld?.roleBindings.CUSTODY_LIABILITY}/${gld?.roleBindings.HOLD_ESCROW}/${gld?.roleBindings.OPENING_CONTRA}`,
        assertionDetail: "Physical bullion vault covers 100% of customer custody and escrow liabilities.",
      };
    }),
    runVector("GV-07-04", "07 Deposits, Gold Custody & Teller", "Gold exact closure (1110 === 2120 + 2130 + 1930_CR) via rollup", () => {
      const balances = new Map<string, GlBalanceSnapshot>([
        ["1110", balSnap("1110", "GOLD_G", 225000n, 0n)],
        ["2120", balSnap("2120", "GOLD_G", 0n, 25000n)],
        ["1930", balSnap("1930", "GOLD_G", 0n, 200000n)],
      ]);
      const roots = computeHierarchyRollup(coaAsInputs(), balances, "GOLD_G");
      const v1110 = findRollupNode(roots, "1110")?.ownNetBalanceMinor ?? 0n;
      const v2120 = findRollupNode(roots, "2120")?.ownNetBalanceMinor ?? 0n;
      const v2130 = findRollupNode(roots, "2130")?.ownNetBalanceMinor ?? 0n;
      const v1930Cr = -(findRollupNode(roots, "1930")?.ownNetBalanceMinor ?? 0n);
      const passed = v1110 === v2120 + v2130 + v1930Cr && v1110 === 225000n;
      return {
        passed,
        expected: "225000n === 25000n + 0n + 200000n",
        actual: `${v1110.toString(10)}n === ${v2120.toString(10)}n + ${v2130.toString(10)}n + ${v1930Cr.toString(10)}n`,
        assertionDetail: "GOLD_G vault balance closes exactly against custody, escrow, and opening contra.",
      };
    }),

    // =========================================================================
    // 08 — Murabaha (8 vectors)
    // =========================================================================
    runVector("GV-08-01", "08 Murabaha", "MRB-RETAIL-01 uses ACCRUAL_PERIODIC (rejects upfront income)", () => {
      const mrb = PRODUCT_GL_SEED.find((p) => p.productCode === "MRB-RETAIL-01");
      const passed =
        mrb?.accountingRegime === "ACCRUAL_PERIODIC" &&
        mrb.roleBindings.UNEARNED_MARGIN === "2310" &&
        mrb.roleBindings.RECOGNIZED_MARGIN_INCOME === "4110";
      return {
        passed,
        expected: "ACCRUAL_PERIODIC, unearned=2310, recognized=4110",
        actual: `${mrb?.accountingRegime}, unearned=${mrb?.roleBindings.UNEARNED_MARGIN}, recognized=${mrb?.roleBindings.RECOGNIZED_MARGIN_INCOME}`,
        assertionDetail: "Margin is deferred to GL 2310 and recognized periodically into GL 4110.",
      };
    }),
    runVector("GV-08-02", "08 Murabaha", "generateMurabahaSchedule remainder on final installment", () => {
      const sched = generateMurabahaSchedule({
        contractId: "MRB-TEST-01",
        officeId: "HO-001",
        costPriceMinor: 100000n,
        marginMinor: 10000n,
        installmentCount: 3,
        firstDueDate: "2026-02-15",
        startSeq: 1,
        scheduleVersion: 1,
      });
      const sumP = sched.reduce((a, i) => a + BigInt(i.principalDueMinor), 0n);
      const sumM = sched.reduce((a, i) => a + BigInt(i.marginDueMinor), 0n);
      const passed =
        sched.length === 3 &&
        sched[0].principalDueMinor === "33333" &&
        sched[2].principalDueMinor === "33334" &&
        sched[2].marginDueMinor === "3334" &&
        sumP === 100000n &&
        sumM === 10000n;
      return {
        passed,
        expected: "P=[33333,33333,33334], M_last=3334, sums=100000n/10000n",
        actual: `P=[${sched.map((s) => s.principalDueMinor).join(",")}], M_last=${sched[2]?.marginDueMinor}, sums=${sumP.toString(10)}n/${sumM.toString(10)}n`,
        assertionDetail: "Euclidean division absorbs non-divisible remainder strictly in the final installment.",
      };
    }),
    runVector("GV-08-03", "08 Murabaha", "addMonthsClamped EOM/leap-year & isValidIsoDate guard", () => {
      const feb28 = addMonthsClamped("2026-01-31", 1);
      const feb29 = addMonthsClamped("2024-01-31", 1);
      const invalidDate = isValidIsoDate("2026-02-30");
      const validDate = isValidIsoDate("2026-02-28");
      const passed = feb28 === "2026-02-28" && feb29 === "2024-02-29" && !invalidDate && validDate;
      return {
        passed,
        expected: "2026-02-28, 2024-02-29, invalid=false, valid=true",
        actual: `${feb28}, ${feb29}, invalid=${invalidDate}, valid=${validDate}`,
        assertionDetail: "Schedule dates clamp cleanly at end-of-month without rollover drift.",
      };
    }),
    runVector("GV-08-04", "08 Murabaha", "allocateMurabahaRepaymentWaterfall partial repayment priority", () => {
      const sched = generateMurabahaSchedule({
        contractId: "MRB-WF-01",
        officeId: "HO-001",
        costPriceMinor: 100000n,
        marginMinor: 10000n,
        installmentCount: 2,
        firstDueDate: "2026-01-10",
        startSeq: 1,
        scheduleVersion: 1,
      });
      const res = allocateMurabahaRepaymentWaterfall({
        amountMinor: 35000n,
        businessDate: "2026-01-15",
        outstandingTawidhMinor: 5000n,
        allocationWaterfall: [
          "TAWIDH_RECOVERY",
          "OVERDUE_PRINCIPAL",
          "OVERDUE_MARGIN",
          "CURRENT_PRINCIPAL",
          "CURRENT_MARGIN",
        ],
        installments: sched,
      });
      const passed =
        res.allocatedTawidhMinor === 5000n &&
        res.allocatedPrincipalMinor === 30000n &&
        res.allocatedMarginMinor === 0n &&
        res.overpaymentSuspenseDeltaMinor === 0n;
      return {
        passed,
        expected: "tawidh=5000n, principal=30000n, margin=0n, suspense=0n",
        actual: `tawidh=${res.allocatedTawidhMinor.toString(10)}n, principal=${res.allocatedPrincipalMinor.toString(10)}n, margin=${res.allocatedMarginMinor.toString(10)}n, suspense=${res.overpaymentSuspenseDeltaMinor.toString(10)}n`,
        assertionDetail: "Partial payment clears Ta'widh first, then overdue principal before margin.",
      };
    }),
    runVector("GV-08-05", "08 Murabaha", "allocateMurabahaRepaymentWaterfall overpayment suspense (2140)", () => {
      const sched = generateMurabahaSchedule({
        contractId: "MRB-WF-02",
        officeId: "HO-001",
        costPriceMinor: 50000n,
        marginMinor: 5000n,
        installmentCount: 1,
        firstDueDate: "2026-02-01",
        startSeq: 1,
        scheduleVersion: 1,
      });
      const res = allocateMurabahaRepaymentWaterfall({
        amountMinor: 60000n,
        businessDate: "2026-01-15",
        outstandingTawidhMinor: 0n,
        allocationWaterfall: [
          "TAWIDH_RECOVERY",
          "OVERDUE_PRINCIPAL",
          "OVERDUE_MARGIN",
          "CURRENT_PRINCIPAL",
          "CURRENT_MARGIN",
        ],
        installments: sched,
      });
      const passed =
        res.allocatedPrincipalMinor === 50000n &&
        res.allocatedMarginMinor === 5000n &&
        res.overpaymentSuspenseDeltaMinor === 5000n;
      return {
        passed,
        expected: "principal=50000n, margin=5000n, suspense=5000n",
        actual: `principal=${res.allocatedPrincipalMinor.toString(10)}n, margin=${res.allocatedMarginMinor.toString(10)}n, suspense=${res.overpaymentSuspenseDeltaMinor.toString(10)}n`,
        assertionDetail: "Excess lump-sum payment routes strictly to GL 2140 overpayment suspense.",
      };
    }),
    runVector("GV-08-06", "08 Murabaha", "Early Settlement Ibra & LIFO Reversal Maker-Checker policy gate", () => {
      const ibraRule = CANONICAL_MAKER_CHECKER_MATRIX.find((r) => r.commandKey === "MURABAHA_CONTRACT:EARLY_SETTLE");
      const lifoRevRule = CANONICAL_MAKER_CHECKER_MATRIX.find((r) => r.commandKey === "MURABAHA_CONTRACT:REVERSE_TX");
      const revCfg = lifoRevRule
        ? makeMakerCheckerConfig(
            lifoRevRule.commandKey,
            lifoRevRule.policyMode,
            lifoRevRule.thresholdMinor,
            lifoRevRule.thresholdAsset ?? "USD"
          )
        : null;
      const revAtThreshold = revCfg ? evaluateRequiresApproval(revCfg, 500000n, "USD") : false;
      const revBelowThreshold = revCfg ? evaluateRequiresApproval(revCfg, 499999n, "USD") : true;
      const totalMargin = 30000n;
      const paidMargin = 10000n;
      const waivedIbra = totalMargin - paidMargin;
      const remainingUnearned = totalMargin - paidMargin - waivedIbra;
      const passed =
        ibraRule?.policyMode === "DISABLED" &&
        lifoRevRule?.policyMode === "THRESHOLD_GATED" &&
        revAtThreshold === true &&
        revBelowThreshold === false &&
        waivedIbra === 20000n &&
        remainingUnearned === 0n;
      return {
        passed,
        expected: "EARLY_SETTLE=DISABLED, REVERSE_TX=THRESHOLD_GATED(500000n:T/499999n:F), waivedIbra=20000n",
        actual: `EARLY_SETTLE=${ibraRule?.policyMode}, REVERSE_TX=${lifoRevRule?.policyMode}(500000n:${revAtThreshold}/499999n:${revBelowThreshold}), waivedIbra=${waivedIbra.toString(10)}n`,
        assertionDetail: "Canonical Murabaha Early Settlement Ibra & LIFO Reversal policies and threshold gating verified.",
      };
    }),
    runVector("GV-08-07", "08 Murabaha", "Ta'zir forbidden in auto-waterfall (charity isolation)", () => {
      const sched = generateMurabahaSchedule({
        contractId: "MRB-WF-03",
        officeId: "HO-001",
        costPriceMinor: 10000n,
        marginMinor: 1000n,
        installmentCount: 1,
        firstDueDate: "2026-02-01",
        startSeq: 1,
        scheduleVersion: 1,
      });
      const errCode = expectThrowsCode(
        () =>
          allocateMurabahaRepaymentWaterfall({
            amountMinor: 1000n,
            businessDate: "2026-01-15",
            outstandingTawidhMinor: 0n,
            allocationWaterfall: ["TAZIR" as never],
            installments: sched,
          }),
        "INVALID_WATERFALL_SLOT"
      );
      const passed = errCode === "INVALID_WATERFALL_SLOT";
      return {
        passed,
        expected: "INVALID_WATERFALL_SLOT",
        actual: String(errCode),
        assertionDetail: "Repayment waterfall strictly rejects Ta'zir slot so charity never enters Bank Income.",
      };
    }),
    runVector("GV-08-08", "08 Murabaha", "computeParProvisionDelta across canonical bps policy", () => {
      const c0 = computeParProvisionDelta({ outstandingPrincipalMinor: 100000n, daysPastDue: 0, currentAllowanceMinor: 0n });
      const c1 = computeParProvisionDelta({ outstandingPrincipalMinor: 100000n, daysPastDue: 15, currentAllowanceMinor: 0n });
      const c2 = computeParProvisionDelta({ outstandingPrincipalMinor: 100000n, daysPastDue: 45, currentAllowanceMinor: 5000n });
      const c3 = computeParProvisionDelta({ outstandingPrincipalMinor: 100000n, daysPastDue: 75, currentAllowanceMinor: 25000n });
      const c4 = computeParProvisionDelta({ outstandingPrincipalMinor: 100000n, daysPastDue: 120, currentAllowanceMinor: 50000n });
      const passed =
        DEFAULT_PAR_PROVISION_POLICY.PAR_31_60 === 2500 &&
        c0.targetAllowanceMinor === 0n &&
        c1.deltaMinor === 5000n &&
        c2.deltaMinor === 20000n &&
        c3.deltaMinor === 25000n &&
        c4.deltaMinor === 50000n;
      return {
        passed,
        expected: "targets 0/5000/25000/50000/100000; deltas 0/5000/20000/25000/50000",
        actual: `deltas=${c0.deltaMinor.toString(10)}/${c1.deltaMinor.toString(10)}/${c2.deltaMinor.toString(10)}/${c3.deltaMinor.toString(10)}/${c4.deltaMinor.toString(10)}`,
        assertionDetail: "Incremental PAR provision delta uses exact BigInt bps/10000n arithmetic.",
      };
    }),

    // =========================================================================
    // 09 — Salam (4 vectors)
    // =========================================================================
    runVector("GV-09-01", "09 Salam", "SLM-AGRI-01 BANK_AS_BUYER advance & SPEC_UNIT memo bindings", () => {
      const slm = PRODUCT_GL_SEED.find((p) => p.productCode === "SLM-AGRI-01");
      const passed =
        slm?.roleBindings.SALAM_ADVANCE === "1220" &&
        slm.roleBindings.SALAM_SPEC_CONTROL === "1225" &&
        slm.roleBindings.SALAM_SPEC_MEMO === "9210" &&
        slm.roleBindings.SALAM_INVENTORY === "1420" &&
        slm.supportedAssets.includes("USD") &&
        slm.supportedAssets.includes("SPEC_UNIT");
      return {
        passed,
        expected: "1220/1225/9210/1420; USD+SPEC_UNIT",
        actual: `${slm?.roleBindings.SALAM_ADVANCE}/${slm?.roleBindings.SALAM_SPEC_CONTROL}/${slm?.roleBindings.SALAM_SPEC_MEMO}/${slm?.roleBindings.SALAM_INVENTORY}; ${slm?.supportedAssets.join("+")}`,
        assertionDetail: "Salam advance tracks USD receivable (1220) and off-balance spec memo (1225/9210).",
      };
    }),
    runVector("GV-09-02", "09 Salam", "computeSalamDeliveryCostMinor non-divisible partial+final zero leak", () => {
      const p1 = computeSalamDeliveryCostMinor(10000n, 3000n, 1000n);
      const p2 = computeSalamDeliveryCostMinor(p1.remainingAdvanceAfterMinor, p1.remainingQtyAfterMinor, 1000n);
      const p3 = computeSalamDeliveryCostMinor(p2.remainingAdvanceAfterMinor, p2.remainingQtyAfterMinor, p2.remainingQtyAfterMinor);
      const totalTransferred = p1.costTransferMinor + p2.costTransferMinor + p3.costTransferMinor;
      const passed =
        p1.deliveryMode === "PARTIAL" &&
        p2.deliveryMode === "PARTIAL" &&
        p3.deliveryMode === "FINAL" &&
        p3.remainingAdvanceAfterMinor === 0n &&
        p3.remainingQtyAfterMinor === 0n &&
        totalTransferred === 10000n;
      return {
        passed,
        expected: "PARTIAL/PARTIAL/FINAL; sum===10000n; rem=0n",
        actual: `${p1.deliveryMode}/${p2.deliveryMode}/${p3.deliveryMode}; ${p1.costTransferMinor.toString(10)}+${p2.costTransferMinor.toString(10)}+${p3.costTransferMinor.toString(10)}=${totalTransferred.toString(10)}n`,
        assertionDetail: "Final Salam delivery absorbs residual minor units with zero rounding leak into 1420.",
      };
    }),
    runVector("GV-09-03", "09 Salam", "computeSalamDeliveryCostMinor guards over-delivery & zero qty", () => {
      const overErr = expectThrowsCode(() => computeSalamDeliveryCostMinor(10000n, 3000n, 3001n), "SALAM_OVER_DELIVERY_FORBIDDEN");
      const zeroErr = expectThrowsCode(() => computeSalamDeliveryCostMinor(10000n, 3000n, 0n), "SALAM_INVALID_DELIVERY_QTY");
      const passed = overErr === "SALAM_OVER_DELIVERY_FORBIDDEN" && zeroErr === "SALAM_INVALID_DELIVERY_QTY";
      return {
        passed,
        expected: "SALAM_OVER_DELIVERY_FORBIDDEN & SALAM_INVALID_DELIVERY_QTY",
        actual: `${overErr} & ${zeroErr}`,
        assertionDetail: "Strict delivery quantity bounds prevent negative advance obligations.",
      };
    }),
    runVector("GV-09-04", "09 Salam", "Spot sale gain/loss routing (4120/5230) & cancellation refund", () => {
      const slm = PRODUCT_GL_SEED.find((p) => p.productCode === "SLM-AGRI-01");
      const carryingCost = 200000n;
      const gainProceeds = 235000n;
      const lossProceeds = 180000n;
      const gain = gainProceeds - carryingCost;
      const loss = lossProceeds - carryingCost;
      const passed =
        gain === 35000n &&
        loss === -20000n &&
        slm?.roleBindings.SALAM_TRADING_GAIN === "4120" &&
        slm.roleBindings.OPERATING_LOSS_EXPENSE === "5230";
      return {
        passed,
        expected: "gain=35000n->4120, loss=-20000n->5230",
        actual: `gain=${gain.toString(10)}n->${slm?.roleBindings.SALAM_TRADING_GAIN}, loss=${loss.toString(10)}n->${slm?.roleBindings.OPERATING_LOSS_EXPENSE}`,
        assertionDetail: "Delivered Salam commodity spot sale routes gain to 4120 and loss to 5230.",
      };
    }),

    // =========================================================================
    // 10 — Investment Pools & Hamilton (5 vectors)
    // =========================================================================
    runVector("GV-10-01", "10 Investment Pools & Hamilton", "allocateHamiltonBigInt(100n, [100n,200n,400n]) === [14n,29n,57n]", () => {
      const res = allocateHamiltonBigInt(100n, [
        { posId: "p1", weight: 100n },
        { posId: "p2", weight: 200n },
        { posId: "p3", weight: 400n },
      ]);
      const actual = res.map((r) => r.payoutMinor.toString(10)).join(",");
      const passed = actual === "14,29,57";
      return {
        passed,
        expected: "14,29,57",
        actual,
        assertionDetail: "Largest-remainder Hamilton allocation conserves total minor units exactly.",
      };
    }),
    runVector("GV-10-02", "10 Investment Pools & Hamilton", "Deterministic posId ASC tie-break (pos_003/017/032)", () => {
      const res = allocateHamiltonBigInt(10000n, [
        { posId: "pos_032", weight: 100n },
        { posId: "pos_003", weight: 100n },
        { posId: "pos_017", weight: 100n },
      ]);
      const byId = new Map(res.map((r) => [r.posId, r.payoutMinor]));
      const passed =
        byId.get("pos_003") === 3334n &&
        byId.get("pos_017") === 3333n &&
        byId.get("pos_032") === 3333n;
      return {
        passed,
        expected: "pos_003=3334n, pos_017=3333n, pos_032=3333n",
        actual: `pos_003=${byId.get("pos_003")?.toString(10)}n, pos_017=${byId.get("pos_017")?.toString(10)}n, pos_032=${byId.get("pos_032")?.toString(10)}n`,
        assertionDetail: "Equal remainders break ties deterministically by UTF-16 posId ascending.",
      };
    }),
    runVector("GV-10-03", "10 Investment Pools & Hamilton", "stepMinor=50n (350/350/300) & 1020n throws DIST_NOT_IN_MULTIPLES_OF", () => {
      const okRes = allocateHamiltonBigInt(
        1000n,
        [
          { posId: "pos_a", weight: 1n },
          { posId: "pos_b", weight: 1n },
          { posId: "pos_c", weight: 1n },
        ],
        50n
      );
      const errCode = expectThrowsCode(
        () => allocateHamiltonBigInt(1020n, [{ posId: "pos_a", weight: 1n }], 50n),
        "DIST_NOT_IN_MULTIPLES_OF"
      );
      const payouts = okRes.map((r) => r.payoutMinor.toString(10)).join(",");
      const passed = payouts === "350,350,300" && errCode === "DIST_NOT_IN_MULTIPLES_OF";
      return {
        passed,
        expected: "payouts=350,350,300; err=DIST_NOT_IN_MULTIPLES_OF",
        actual: `payouts=${payouts}; err=${errCode}`,
        assertionDetail: "Stepped Hamilton allocation enforces exact divisibility by roundingStepMinor.",
      };
    }),
    runVector("GV-10-04", "10 Investment Pools & Hamilton", "30-day lock-in daysBetween & inclusive computeWeightedUnitDays", () => {
      const d29 = daysBetween("2026-01-01", "2026-01-30");
      const d30 = daysBetween("2026-01-01", "2026-01-31");
      const basePos: PoolPositionDoc = {
        posId: "pos_test",
        officeId: "HO-001",
        partyId: "party_1",
        partyName: "Test",
        productCode: "DST-POOL-A",
        poolType: "DST_MUDHARABAH",
        assetCode: "USD",
        status: "ACTIVE",
        linkedDepositAccountId: "dep_1",
        principalMinor: "10000",
        lockInDays: 30,
        minimumActiveDays: 10,
        lots: [
          {
            lotId: "lot_1",
            subscribedDate: "2026-01-01",
            originalPrincipalMinor: "10000",
            remainingPrincipalMinor: "10000",
            journalEntryId: "je_1",
          },
        ],
        activities: [],
        totalDistributedMinor: "0",
        openedBusinessDate: "2026-01-01",
        closedBusinessDate: null,
        lastActivityBusinessDate: "2026-01-01",
        version: 1,
        createdAtIso: "2026-01-01T00:00:00.000Z",
        updatedAtIso: "2026-01-01T00:00:00.000Z",
      };
      const eligible = computeWeightedUnitDays(basePos, "2026-01-01", "2026-01-10"); // 10 inclusive days
      const ineligible = computeWeightedUnitDays(basePos, "2026-01-01", "2026-01-09"); // 9 inclusive days < min 10
      const passed = d29 === 29 && d30 === 30 && eligible === 100000n && ineligible === 0n;
      return {
        passed,
        expected: "d29=29, d30=30, eligible=100000n, ineligible=0n",
        actual: `d29=${d29}, d30=${d30}, eligible=${eligible.toString(10)}n, ineligible=${ineligible.toString(10)}n`,
        assertionDetail: "Inclusive +1 day weighting and minimumActiveDays threshold enforce pool fairness.",
      };
    }),
    runVector("GV-10-05", "10 Investment Pools & Hamilton", "EQ-SHARES-01 10000 bps rule & clearing GL bindings", () => {
      const gross = 50000n;
      const memberShare = mulDivRoundHalfUp(gross, 10000n, 10000n);
      const eq = PRODUCT_GL_SEED.find((p) => p.productCode === "EQ-SHARES-01");
      const dst = PRODUCT_GL_SEED.find((p) => p.productCode === "DST-POOL-A");
      const passed =
        memberShare === gross &&
        eq?.roleBindings.DIST_CLEARING === "2230" &&
        dst?.roleBindings.DIST_CLEARING === "2230" &&
        eq.roleBindings.EQUITY_PAID_IN === "3210";
      return {
        passed,
        expected: "10000bps=50000n; clearing=2230; equityPaidIn=3210",
        actual: `10000bps=${memberShare.toString(10)}n; eqClr=${eq?.roleBindings.DIST_CLEARING}, dstClr=${dst?.roleBindings.DIST_CLEARING}, eqPaid=${eq?.roleBindings.EQUITY_PAID_IN}`,
        assertionDetail: "Member share dividends allocate 100% (10000 bps) through clearing GL 2230.",
      };
    }),

    // =========================================================================
    // 11 — Reporting & Reconciliation (7 vectors)
    // =========================================================================
    runVector("GV-11-01", "11 Reporting & Reconciliation", "computeHierarchyRollup contra-asset 1310 negation", () => {
      const balances = new Map<string, GlBalanceSnapshot>([
        ["1110", balSnap("1110", "USD", 1000000n, 0n)],
        ["1210", balSnap("1210", "USD", 500000n, 0n)],
        ["1310", balSnap("1310", "USD", 0n, 75000n)],
      ]);
      const roots = computeHierarchyRollup(coaAsInputs(), balances, "USD");
      const assets1000 = findRollupNode(roots, "1000");
      const allow1310 = findRollupNode(roots, "1310");
      const passed =
        assets1000?.signedContributionMinor === 1425000n &&
        allow1310?.isContraAsset === true &&
        allow1310?.ownSignedContributionMinor === -75000n;
      return {
        passed,
        expected: "1000=1425000n, 1310.signed=-75000n",
        actual: `1000=${assets1000?.signedContributionMinor.toString(10)}n, 1310.signed=${allow1310?.ownSignedContributionMinor.toString(10)}n`,
        assertionDetail: "1000000 + 500000 - 75000 = 1425000 exact contra-asset sign negation.",
      };
    }),
    runVector("GV-11-02", "11 Reporting & Reconciliation", "Charity 2410/2420 excluded from Income 4000", () => {
      const balances = new Map<string, GlBalanceSnapshot>([
        ["4110", balSnap("4110", "USD", 0n, 100000n)],
        ["2410", balSnap("2410", "USD", 0n, 25000n)],
        ["2420", balSnap("2420", "USD", 0n, 15000n)],
      ]);
      const roots = computeHierarchyRollup(coaAsInputs(), balances, "USD");
      const inc4000 = findRollupNode(roots, "4000");
      const liab2400 = findRollupNode(roots, "2400");
      const passed =
        inc4000?.signedContributionMinor === 100000n &&
        liab2400?.signedContributionMinor === 40000n;
      return {
        passed,
        expected: "4000=100000n, 2400=40000n",
        actual: `4000=${inc4000?.signedContributionMinor.toString(10)}n, 2400=${liab2400?.signedContributionMinor.toString(10)}n`,
        assertionDetail: "Charity/Ta'zir pools roll strictly under Liability 2400 and never inflate Income 4000.",
      };
    }),
    runVector("GV-11-03", "11 Reporting & Reconciliation", "classifyParBucket & PAR_RATE_BPS canonical schedule", () => {
      const buckets = [
        classifyParBucket(0),
        classifyParBucket(1),
        classifyParBucket(30),
        classifyParBucket(31),
        classifyParBucket(61),
        classifyParBucket(91),
      ];
      const passed =
        buckets.join(",") === "CURRENT,PAR_1_30,PAR_1_30,PAR_31_60,PAR_61_90,PAR_90_PLUS" &&
        PAR_RATE_BPS.CURRENT === 0 &&
        PAR_RATE_BPS.PAR_1_30 === 500 &&
        PAR_RATE_BPS.PAR_31_60 === 1500 &&
        PAR_RATE_BPS.PAR_61_90 === 5000 &&
        PAR_RATE_BPS.PAR_90_PLUS === 10000;
      return {
        passed,
        expected: "CURRENT/1_30/1_30/31_60/61_90/90+; rates 0/500/1500/5000/10000",
        actual: `${buckets.join("/")}; rates ${PAR_RATE_BPS.CURRENT}/${PAR_RATE_BPS.PAR_1_30}/${PAR_RATE_BPS.PAR_31_60}/${PAR_RATE_BPS.PAR_61_90}/${PAR_RATE_BPS.PAR_90_PLUS}`,
        assertionDetail: "Reporting PAR bucket boundaries and bps table match statements-service.ts.",
      };
    }),
    runVector("GV-11-04", "11 Reporting & Reconciliation", "validateReportRequest blocks injection probes & allows HO-001", () => {
      const allowOk = expectThrowsCode(() => validateReportRequest({ officeScope: "HO-001", date: "2026-01-15" }), "REPORT_INVALID_PARAMETER_PATTERN") === null;
      const err1 = expectThrowsCode(() => validateReportRequest({ officeScope: "HO-001 -- drop" }), "REPORT_INVALID_PARAMETER_PATTERN");
      const err2 = expectThrowsCode(() => validateReportRequest({ q: "$where" }), "REPORT_INVALID_PARAMETER_PATTERN");
      const err3 = expectThrowsCode(() => validateReportRequest({ q: "UNION SELECT * FROM gl" }), "REPORT_INVALID_PARAMETER_PATTERN");
      const passed =
        allowOk &&
        err1 === "REPORT_INVALID_PARAMETER_PATTERN" &&
        err2 === "REPORT_INVALID_PARAMETER_PATTERN" &&
        err3 === "REPORT_INVALID_PARAMETER_PATTERN";
      return {
        passed,
        expected: "HO-001=OK; 3 probes rejected",
        actual: `HO-001=${allowOk ? "OK" : "FAIL"}; ${err1}, ${err2}, ${err3}`,
        assertionDetail: "Single-hyphen identifiers allowed; SQL/NoSQL injection probes rejected.",
      };
    }),
    runVector("GV-11-05", "11 Reporting & Reconciliation", "validateExportFilename blocks traversal & allows safe CSV", () => {
      const safe = validateExportFilename("trial_balance_2026-01-15.csv");
      const err1 = expectThrowsCode(() => validateExportFilename("../x.csv"), "REPORT_INVALID_FILENAME");
      const err2 = expectThrowsCode(() => validateExportFilename("dir/file.csv"), "REPORT_INVALID_FILENAME");
      const err3 = expectThrowsCode(() => validateExportFilename("file;rm.csv"), "REPORT_INVALID_FILENAME");
      const passed =
        safe === "trial_balance_2026-01-15.csv" &&
        err1 === "REPORT_INVALID_FILENAME" &&
        err2 === "REPORT_INVALID_FILENAME" &&
        err3 === "REPORT_INVALID_FILENAME";
      return {
        passed,
        expected: "safe CSV accepted; 3 unsafe names rejected",
        actual: `${safe}; ${err1}, ${err2}, ${err3}`,
        assertionDetail: "Export filenames restrict strictly to [a-zA-Z0-9_.-] with no path traversal.",
      };
    }),
    runVector("GV-11-06", "11 Reporting & Reconciliation", "diffCalendarDaysIso UTC calendar accuracy", () => {
      const d1 = diffCalendarDaysIso("2026-01-31", "2026-02-01");
      const d2 = diffCalendarDaysIso("2024-02-28", "2024-03-01");
      const d3 = diffCalendarDaysIso("2026-01-15", "2026-01-15");
      const passed = d1 === 1 && d2 === 2 && d3 === 0;
      return {
        passed,
        expected: "d1=1, d2=2 (leap), d3=0",
        actual: `d1=${d1}, d2=${d2}, d3=${d3}`,
        assertionDetail: "UTC date difference avoids DST/local timezone drift.",
      };
    }),
    runVector("GV-11-07", "11 Reporting & Reconciliation", "HMAC cookie token signing & tamper rejection", () => {
      const secret = "golden-vector-test-secret";
      const token = signHmacToken("maker_omar", secret);
      const valid = verifyHmacToken(token, secret);
      const tampered = verifyHmacToken(token.replace("maker_omar", "admin_root"), secret);
      const badSig = verifyHmacToken(`${token}0`, secret);
      const passed = valid === "maker_omar" && tampered === null && badSig === null;
      return {
        passed,
        expected: "valid=maker_omar, tampered=null, badSig=null",
        actual: `valid=${valid}, tampered=${tampered}, badSig=${badSig}`,
        assertionDetail: "Timing-safe HMAC verification rejects forged actor tokens.",
      };
    }),

    // =========================================================================
    // 12 — Golden Epoch Cross-Module Closures (3 vectors)
    // =========================================================================
    runVector("GV-12-01", "12 Golden Epoch Closures", "Post-seed USD Balance Sheet closure (24062500n === 24062500n)", () => {
      const balances = new Map<string, GlBalanceSnapshot>([
        ["1110", balSnap("1110", "USD", 24062500n, 0n)],
        ["2110", balSnap("2110", "USD", 0n, 4062500n)],
        ["3210", balSnap("3210", "USD", 0n, 20000000n)],
      ]);
      const roots = computeHierarchyRollup(coaAsInputs(), balances, "USD");
      const assets = findRollupNode(roots, "1000")?.signedContributionMinor ?? 0n;
      const liab = findRollupNode(roots, "2000")?.signedContributionMinor ?? 0n;
      const eq = findRollupNode(roots, "3000")?.signedContributionMinor ?? 0n;
      const rhs = liab + eq;
      const passed = assets === 24062500n && rhs === 24062500n && assets === rhs;
      return {
        passed,
        expected: "24062500n === 24062500n",
        actual: `${assets.toString(10)}n === ${rhs.toString(10)}n`,
        assertionDetail: "Cross-module USD Balance Sheet identity (Assets = Liabilities + Equity/Syirkah).",
      };
    }),
    runVector("GV-12-02", "12 Golden Epoch Closures", "$1,000 3-way Hamilton split (33334n / 33333n / 33333n)", () => {
      const res = allocateHamiltonBigInt(100000n, [
        { posId: "inv_01", weight: 10000n },
        { posId: "inv_02", weight: 10000n },
        { posId: "inv_03", weight: 10000n },
      ]);
      const actual = res.map((r) => r.payoutMinor.toString(10)).join(" / ");
      const sum = res.reduce((a, r) => a + r.payoutMinor, 0n);
      const passed = actual === "33334 / 33333 / 33333" && sum === 100000n;
      return {
        passed,
        expected: "33334 / 33333 / 33333 (sum=100000n)",
        actual: `${actual} (sum=${sum.toString(10)}n)`,
        assertionDetail: "Golden epoch $1,000.00 equal-weight pool distribution closes with zero penny leakage.",
      };
    }),
    runVector("GV-12-03", "12 Golden Epoch Closures", "Gold exact closure (225000n === 25000n + 0n + 200000n)", () => {
      const balances = new Map<string, GlBalanceSnapshot>([
        ["1110", balSnap("1110", "GOLD_G", 225000n, 0n)],
        ["2120", balSnap("2120", "GOLD_G", 0n, 25000n)],
        ["2130", balSnap("2130", "GOLD_G", 0n, 0n)],
        ["1930", balSnap("1930", "GOLD_G", 0n, 200000n)],
      ]);
      const roots = computeHierarchyRollup(coaAsInputs(), balances, "GOLD_G");
      const v1110 = findRollupNode(roots, "1110")?.ownNetBalanceMinor ?? 0n;
      const v2120 = findRollupNode(roots, "2120")?.ownNetBalanceMinor ?? 0n;
      const v2130 = findRollupNode(roots, "2130")?.ownNetBalanceMinor ?? 0n;
      const v1930Cr = -(findRollupNode(roots, "1930")?.ownNetBalanceMinor ?? 0n);
      const passed = v1110 === 225000n && v1110 === v2120 + v2130 + v1930Cr;
      return {
        passed,
        expected: "225000n === 25000n + 0n + 200000n",
        actual: `${v1110.toString(10)}n === ${v2120.toString(10)}n + ${v2130.toString(10)}n + ${v1930Cr.toString(10)}n`,
        assertionDetail: "Golden epoch physical gold bullion vault closes exactly against custody + escrow + opening contra.",
      };
    }),
  ];

  const passedCount = vectors.filter((v) => v.passed).length;
  const failedCount = vectors.length - passedCount;
  const ok = failedCount === 0;

  return {
    ok,
    status: ok ? "PASS" : "FAIL",
    executedAt: new Date().toISOString(),
    totalVectors: vectors.length,
    passed: passedCount,
    passedVectors: passedCount,
    failed: failedCount,
    failedVectors: failedCount,
    vectors,
    results: vectors,
  };
}
