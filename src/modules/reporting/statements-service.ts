import "server-only";
import type { Firestore } from "firebase-admin/firestore";
import { getFirebaseAdmin, epochColFromCtx } from "@/lib/firebase-admin";
import type { ExecutionContext } from "@/lib/context";
import { BankingError } from "@/lib/errors";
import { mulDivRoundHalfUp, type AssetCode } from "@/lib/money";
import { COA_SEED } from "@/modules/ledger/coa-seed";
import type { GlAccountDoc, GlBalanceDoc } from "@/modules/ledger/types";
import type {
  MurabahaContractDoc,
  ParAgingBucket,
} from "@/modules/contracts/murabaha-types";
import type {
  AssetTrialBalanceSection,
  CoaAccountInput,
  GlBalanceSnapshot,
  HierarchyRollupNode,
  IncomeStatementReport,
  MultiAssetBalanceSchedule,
  ParAgingReport,
  ParBucketSummary,
  ReportOfficeScope,
  ShariaBalanceSheetReport,
  TrialBalanceReport,
} from "./types";

const REPORTED_ASSETS: readonly AssetCode[] = [
  "USD",
  "GOLD_G",
  "SPEC_UNIT",
] as const;

export const PAR_RATE_BPS: Readonly<Record<ParAgingBucket, number>> = {
  CURRENT: 0,
  PAR_1_30: 500,
  PAR_31_60: 1500,
  PAR_61_90: 5000,
  PAR_90_PLUS: 10000,
} as const;

const PAR_BUCKET_ORDER: readonly ParAgingBucket[] = [
  "CURRENT",
  "PAR_1_30",
  "PAR_31_60",
  "PAR_61_90",
  "PAR_90_PLUS",
] as const;

const INJECTION_PATTERNS: readonly RegExp[] = [
  /--/,
  /\/\*/,
  /;/,
  /\bunion\s+select\b/i,
  /\bor\s+1\s*=\s*1\b/i,
  /\$where\b/i,
  /\$regex\b/i,
];

const EXPORT_FILENAME_REGEX = /^[a-zA-Z0-9_.-]+$/;

function resolveDb(dbOverride?: Firestore): Firestore {
  return dbOverride ?? getFirebaseAdmin().db;
}

/**
 * Validates report parameters against SQL/NoSQL injection probes.
 * Single hyphens inside identifiers like "HO-001" or ISO dates "2026-01-15" are allowed.
 */
export function validateReportRequest(
  params: Record<string, string | number | boolean | null | undefined>
): void {
  for (const [key, value] of Object.entries(params)) {
    if (value === null || value === undefined || typeof value !== "string") {
      continue;
    }
    for (const pattern of INJECTION_PATTERNS) {
      if (pattern.test(value)) {
        throw new BankingError(
          "REPORT_INVALID_PARAMETER_PATTERN",
          400,
          `Invalid or disallowed pattern detected in report parameter "${key}".`,
          { parameter: key }
        );
      }
    }
  }
}

/**
 * Validates export filenames to prevent path traversal or unsafe characters.
 */
export function validateExportFilename(name: string): string {
  const trimmed = name.trim();
  if (
    !trimmed ||
    trimmed.includes("..") ||
    trimmed.includes("/") ||
    trimmed.includes("\\") ||
    !EXPORT_FILENAME_REGEX.test(trimmed)
  ) {
    throw new BankingError(
      "REPORT_INVALID_FILENAME",
      400,
      `Invalid export filename "${name}". Only [a-zA-Z0-9_.-] without path traversal is permitted.`
    );
  }
  return trimmed;
}

/**
 * Pure helper classifying days past due into canonical PAR aging bucket.
 */
export function classifyParBucket(dpd: number): ParAgingBucket {
  if (dpd <= 0) return "CURRENT";
  if (dpd <= 30) return "PAR_1_30";
  if (dpd <= 60) return "PAR_31_60";
  if (dpd <= 90) return "PAR_61_90";
  return "PAR_90_PLUS";
}

function isContraAssetAccount(acct: CoaAccountInput): boolean {
  return acct.classification === "ASSET" && acct.normalSide === "CREDIT";
}

/**
 * Pure BigInt recursive COA hierarchy rollup.
 * - Normal DEBIT accounts: netBalanceMinor = debit - credit
 * - Normal CREDIT accounts: netBalanceMinor = credit - debit
 * - CONTRA_ASSET accounts (ASSET + CREDIT, e.g., 1300, 1310, 1320):
 *     netBalanceMinor is positive contra total (credit - debit),
 *     signedContributionMinor is -netBalanceMinor so 1000 Assets = DEBIT assets - CREDIT contra-assets.
 */
export function computeHierarchyRollup(
  coaAccounts: readonly CoaAccountInput[],
  balances: ReadonlyMap<string, GlBalanceSnapshot>,
  assetCode: AssetCode
): HierarchyRollupNode[] {
  const byCode = new Map<string, CoaAccountInput>();
  const childrenByParent = new Map<string | null, CoaAccountInput[]>();

  for (const acct of coaAccounts) {
    byCode.set(acct.glCode, acct);
    const parentKey = acct.parentId ?? null;
    const list = childrenByParent.get(parentKey);
    if (list) {
      list.push(acct);
    } else {
      childrenByParent.set(parentKey, [acct]);
    }
  }

  // Sort siblings deterministically by glCode
  for (const list of childrenByParent.values()) {
    list.sort((a, b) => a.glCode.localeCompare(b.glCode));
  }

  const visited = new Set<string>();

  function buildNode(acct: CoaAccountInput): HierarchyRollupNode {
    if (visited.has(acct.glCode)) {
      throw new BankingError(
        "COA_HIERARCHY_CYCLE",
        500,
        `Cycle detected in COA hierarchy at account ${acct.glCode}.`
      );
    }
    visited.add(acct.glCode);

    const contra = isContraAssetAccount(acct);
    const bal = balances.get(acct.glCode);
    const ownDebitMinor =
      bal && bal.assetCode === assetCode ? bal.debitTotalMinor : 0n;
    const ownCreditMinor =
      bal && bal.assetCode === assetCode ? bal.creditTotalMinor : 0n;
    const ownNetBalanceMinor =
      acct.normalSide === "DEBIT"
        ? ownDebitMinor - ownCreditMinor
        : ownCreditMinor - ownDebitMinor;
    const ownSignedContributionMinor = contra
      ? -ownNetBalanceMinor
      : ownNetBalanceMinor;

    const childAccounts = childrenByParent.get(acct.glCode) ?? [];
    const childNodes = childAccounts.map((child) => buildNode(child));

    let debitTotalMinor = ownDebitMinor;
    let creditTotalMinor = ownCreditMinor;
    let netBalanceMinor = ownNetBalanceMinor;
    let signedContributionMinor = ownSignedContributionMinor;

    if (childNodes.length > 0) {
      if (acct.usage === "HEADER") {
        // Pure sum of children plus any own direct posting (normally 0 for HEADER)
        if (contra) {
          let sumContra = ownNetBalanceMinor;
          let sumSigned = ownSignedContributionMinor;
          for (const c of childNodes) {
            sumContra += c.netBalanceMinor;
            sumSigned += c.signedContributionMinor;
          }
          netBalanceMinor = sumContra;
          signedContributionMinor = sumSigned;
        } else {
          let sumSigned = ownSignedContributionMinor;
          for (const c of childNodes) {
            sumSigned += c.signedContributionMinor;
          }
          signedContributionMinor = sumSigned;
          netBalanceMinor = sumSigned;
        }
      } else {
        for (const c of childNodes) {
          signedContributionMinor += c.signedContributionMinor;
          netBalanceMinor += c.netBalanceMinor;
        }
      }
      for (const c of childNodes) {
        debitTotalMinor += c.debitTotalMinor;
        creditTotalMinor += c.creditTotalMinor;
      }
    }

    return {
      glCode: acct.glCode,
      name: acct.name,
      parentId: acct.parentId,
      classification: acct.classification,
      usage: acct.usage,
      normalSide: acct.normalSide,
      isContraAsset: contra,
      ownDebitMinor,
      ownCreditMinor,
      ownNetBalanceMinor,
      ownSignedContributionMinor,
      debitTotalMinor,
      creditTotalMinor,
      netBalanceMinor,
      signedContributionMinor,
      children: childNodes,
    };
  }

  const roots = (childrenByParent.get(null) ?? []).filter(
    (a) => a.parentId === null || !byCode.has(a.parentId)
  );
  return roots.map((r) => buildNode(r));
}

function findNode(
  nodes: readonly HierarchyRollupNode[],
  glCode: string
): HierarchyRollupNode | null {
  for (const node of nodes) {
    if (node.glCode === glCode) return node;
    const found = findNode(node.children, glCode);
    if (found) return found;
  }
  return null;
}

function collectDetailNodes(
  nodes: readonly HierarchyRollupNode[],
  out: HierarchyRollupNode[] = []
): HierarchyRollupNode[] {
  for (const node of nodes) {
    if (node.usage === "DETAIL") {
      out.push(node);
    }
    if (node.children.length > 0) {
      collectDetailNodes(node.children, out);
    }
  }
  return out;
}

function containsGlCode(
  node: HierarchyRollupNode | null,
  targetGlCode: string
): boolean {
  if (!node) return false;
  if (node.glCode === targetGlCode) return true;
  return node.children.some((c) => containsGlCode(c, targetGlCode));
}

function parseMinorString(val: string | undefined | null): bigint {
  if (!val) return 0n;
  return BigInt(val);
}

function parseOfficeScope(
  ctx: ExecutionContext,
  officeScope?: ReportOfficeScope
): ReportOfficeScope {
  const scope = (officeScope ?? ctx.officeId).trim();
  validateReportRequest({ officeScope: scope });
  return scope || ctx.officeId;
}

async function loadCoaAccounts(
  db: Firestore,
  ctx: ExecutionContext
): Promise<CoaAccountInput[]> {
  const snap = await epochColFromCtx(db, ctx, "gl_accounts").get();
  if (snap.empty) {
    return COA_SEED.map((row) => ({
      glCode: row.glCode,
      name: row.name,
      parentId: row.parentId,
      classification: row.classification,
      usage: row.usage,
      normalSide: row.normalSide,
    }));
  }
  return snap.docs.map((doc) => {
    const d = doc.data() as GlAccountDoc;
    return {
      glCode: d.glCode,
      name: d.name,
      parentId: d.parentId ?? null,
      classification: d.classification,
      usage: d.usage,
      normalSide: d.normalSide,
    };
  });
}

async function loadAggregatedBalances(
  db: Firestore,
  ctx: ExecutionContext,
  officeScope: ReportOfficeScope
): Promise<Map<AssetCode, Map<string, GlBalanceSnapshot>>> {
  const baseRef = epochColFromCtx(db, ctx, "gl_balances");
  const snap =
    officeScope === "ALL"
      ? await baseRef.get()
      : await baseRef.where("officeId", "==", officeScope).get();

  const byAsset = new Map<AssetCode, Map<string, GlBalanceSnapshot>>();
  for (const asset of REPORTED_ASSETS) {
    byAsset.set(asset, new Map<string, GlBalanceSnapshot>());
  }

  for (const doc of snap.docs) {
    const d = doc.data() as GlBalanceDoc;
    const assetMap = byAsset.get(d.assetCode);
    if (!assetMap) continue;
    const existing = assetMap.get(d.glCode);
    const debit = parseMinorString(d.debitTotalMinor);
    const credit = parseMinorString(d.creditTotalMinor);
    if (existing) {
      existing.debitTotalMinor += debit;
      existing.creditTotalMinor += credit;
    } else {
      assetMap.set(d.glCode, {
        glCode: d.glCode,
        assetCode: d.assetCode,
        debitTotalMinor: debit,
        creditTotalMinor: credit,
      });
    }
  }

  return byAsset;
}

function getNetBySide(
  assetMap: ReadonlyMap<string, GlBalanceSnapshot> | undefined,
  glCode: string,
  side: "DEBIT" | "CREDIT"
): bigint {
  const snap = assetMap?.get(glCode);
  if (!snap) return 0n;
  return side === "DEBIT"
    ? snap.debitTotalMinor - snap.creditTotalMinor
    : snap.creditTotalMinor - snap.debitTotalMinor;
}

function buildAssetTrialBalanceSection(
  coaAccounts: readonly CoaAccountInput[],
  assetBalances: ReadonlyMap<string, GlBalanceSnapshot>,
  assetCode: AssetCode
): AssetTrialBalanceSection {
  const rows = computeHierarchyRollup(coaAccounts, assetBalances, assetCode);
  const detailRows = collectDetailNodes(rows);

  let totalDetailDebitsMinor = 0n;
  let totalDetailCreditsMinor = 0n;
  for (const d of detailRows) {
    totalDetailDebitsMinor += d.ownDebitMinor;
    totalDetailCreditsMinor += d.ownCreditMinor;
  }

  const deltaMinor = totalDetailDebitsMinor - totalDetailCreditsMinor;
  return {
    assetCode,
    rows,
    detailRows,
    totalDetailDebitsMinor,
    totalDetailCreditsMinor,
    deltaMinor,
    balanced: deltaMinor === 0n,
  };
}

export async function buildTrialBalanceReport(
  ctx: ExecutionContext,
  officeScope?: ReportOfficeScope,
  dbOverride?: Firestore
): Promise<TrialBalanceReport> {
  const scope = parseOfficeScope(ctx, officeScope);
  const db = resolveDb(dbOverride);
  const [coaAccounts, balancesByAsset] = await Promise.all([
    loadCoaAccounts(db, ctx),
    loadAggregatedBalances(db, ctx, scope),
  ]);

  const sections = REPORTED_ASSETS.map((assetCode) =>
    buildAssetTrialBalanceSection(
      coaAccounts,
      balancesByAsset.get(assetCode) ?? new Map(),
      assetCode
    )
  );

  return {
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    businessDate: ctx.businessDate,
    officeScope: scope,
    generatedAtIso: ctx.nowIso || new Date().toISOString(),
    sections,
    allAssetsBalanced: sections.every((s) => s.balanced),
  };
}

export async function buildShariaBalanceSheetReport(
  ctx: ExecutionContext,
  officeScope?: ReportOfficeScope,
  dbOverride?: Firestore
): Promise<ShariaBalanceSheetReport> {
  const scope = parseOfficeScope(ctx, officeScope);
  const db = resolveDb(dbOverride);
  const [coaAccounts, balancesByAsset] = await Promise.all([
    loadCoaAccounts(db, ctx),
    loadAggregatedBalances(db, ctx, scope),
  ]);

  const usdBalances = balancesByAsset.get("USD") ?? new Map();
  const goldBalances = balancesByAsset.get("GOLD_G") ?? new Map();
  const specBalances = balancesByAsset.get("SPEC_UNIT") ?? new Map();

  const usdTree = computeHierarchyRollup(coaAccounts, usdBalances, "USD");
  const assetTree = findNode(usdTree, "1000");
  const liabilityTree = findNode(usdTree, "2000");
  const equityAndDstTree = findNode(usdTree, "3000");
  const contraTree = findNode(usdTree, "1300");
  const tempSyirkahNode = findNode(usdTree, "3100");
  const paidInEquityNode = findNode(usdTree, "3200");
  const incomeNode = findNode(usdTree, "4000");
  const expenseNode = findNode(usdTree, "5000");

  const contraAssetsMinor = contraTree?.netBalanceMinor ?? 0n;
  const netAssetsMinor = assetTree?.signedContributionMinor ?? 0n;
  const grossAssetsMinor = netAssetsMinor + contraAssetsMinor;

  const totalLiabilitiesMinor = liabilityTree?.netBalanceMinor ?? 0n;
  const charityTazirMinor = getNetBySide(usdBalances, "2410", "CREDIT");
  const charityPurificationMinor = getNetBySide(usdBalances, "2420", "CREDIT");
  const charityPoolLiabilityMinor = charityTazirMinor + charityPurificationMinor;

  const tempSyirkahFundsMinor = tempSyirkahNode?.netBalanceMinor ?? 0n;
  const paidInEquityMinor = paidInEquityNode?.netBalanceMinor ?? 0n;
  const currentPeriodSurplusMinor =
    (incomeNode?.netBalanceMinor ?? 0n) - (expenseNode?.netBalanceMinor ?? 0n);

  const totalRightHandSideMinor =
    totalLiabilitiesMinor +
    tempSyirkahFundsMinor +
    paidInEquityMinor +
    currentPeriodSurplusMinor;

  const balanceSheetDeltaMinor = netAssetsMinor - totalRightHandSideMinor;

  // Multi-asset schedules (GOLD_G & SPEC_UNIT)
  const goldVaultMinor = getNetBySide(goldBalances, "1110", "DEBIT");
  const goldCustodyLiabMinor = getNetBySide(goldBalances, "2120", "CREDIT");
  const goldHoldEscrowMinor = getNetBySide(goldBalances, "2130", "CREDIT");
  const goldOpeningContraMinor = getNetBySide(goldBalances, "1930", "CREDIT");
  const goldReserveCoverageOk =
    goldVaultMinor >= goldCustodyLiabMinor + goldHoldEscrowMinor;
  const goldExactClosureDeltaMinor =
    goldVaultMinor -
    (goldCustodyLiabMinor + goldHoldEscrowMinor + goldOpeningContraMinor);

  const salamSpecControlMinor = getNetBySide(specBalances, "1225", "DEBIT");
  const salamSpecMemoMinor = getNetBySide(specBalances, "9210", "CREDIT");
  const salamSpecClosureDeltaMinor =
    salamSpecControlMinor - salamSpecMemoMinor;

  const multiAssetSchedule: MultiAssetBalanceSchedule = {
    goldVaultMinor,
    goldCustodyLiabMinor,
    goldHoldEscrowMinor,
    goldOpeningContraMinor,
    goldReserveCoverageOk,
    goldExactClosureDeltaMinor,
    salamSpecControlMinor,
    salamSpecMemoMinor,
    salamSpecClosureDeltaMinor,
  };

  return {
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    businessDate: ctx.businessDate,
    officeScope: scope,
    generatedAtIso: ctx.nowIso || new Date().toISOString(),
    assetCode: "USD",
    assetTree,
    liabilityTree,
    equityAndDstTree,
    grossAssetsMinor,
    contraAssetsMinor,
    netAssetsMinor,
    totalLiabilitiesMinor,
    charityPoolLiabilityMinor,
    tempSyirkahFundsMinor,
    paidInEquityMinor,
    currentPeriodSurplusMinor,
    totalRightHandSideMinor,
    balanceSheetDeltaMinor,
    balanced: balanceSheetDeltaMinor === 0n,
    multiAssetSchedule,
  };
}

export async function buildIncomeStatementReport(
  ctx: ExecutionContext,
  officeScope?: ReportOfficeScope,
  dbOverride?: Firestore
): Promise<IncomeStatementReport> {
  const scope = parseOfficeScope(ctx, officeScope);
  const db = resolveDb(dbOverride);
  const [coaAccounts, balancesByAsset] = await Promise.all([
    loadCoaAccounts(db, ctx),
    loadAggregatedBalances(db, ctx, scope),
  ]);

  const usdBalances = balancesByAsset.get("USD") ?? new Map();
  const usdTree = computeHierarchyRollup(coaAccounts, usdBalances, "USD");
  const incomeTree = findNode(usdTree, "4000");
  const expenseTree = findNode(usdTree, "5000");

  const totalOperatingIncomeMinor = incomeTree?.netBalanceMinor ?? 0n;
  const totalOperatingExpenseMinor = expenseTree?.netBalanceMinor ?? 0n;
  const netOperatingSurplusMinor =
    totalOperatingIncomeMinor - totalOperatingExpenseMinor;

  // Hard Shariah verification: 2410 (Ta'zir) and 2420 (Purification) must never appear under 4000
  const charityExcludedVerified =
    !containsGlCode(incomeTree, "2410") && !containsGlCode(incomeTree, "2420");

  const tazirPoolMinor = getNetBySide(usdBalances, "2410", "CREDIT");
  const purificationPoolMinor = getNetBySide(usdBalances, "2420", "CREDIT");

  return {
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    businessDate: ctx.businessDate,
    officeScope: scope,
    generatedAtIso: ctx.nowIso || new Date().toISOString(),
    assetCode: "USD",
    incomeTree,
    expenseTree,
    totalOperatingIncomeMinor,
    totalOperatingExpenseMinor,
    netOperatingSurplusMinor,
    charityExcludedVerified,
    charityFundsStatement: {
      tazirPoolMinor,
      purificationPoolMinor,
      totalCharityFundsMinor: tazirPoolMinor + purificationPoolMinor,
    },
  };
}

export async function computeParAgingReport(
  ctx: ExecutionContext,
  officeScope?: ReportOfficeScope,
  dbOverride?: Firestore
): Promise<ParAgingReport> {
  const scope = parseOfficeScope(ctx, officeScope);
  const db = resolveDb(dbOverride);

  const contractsRef = epochColFromCtx(db, ctx, "murabaha_contracts");
  const glRef = epochColFromCtx(db, ctx, "gl_balances");

  const [contractsSnap, glSnap] = await Promise.all([
    scope === "ALL"
      ? contractsRef.get()
      : contractsRef.where("officeId", "==", scope).get(),
    scope === "ALL"
      ? glRef.get()
      : glRef.where("officeId", "==", scope).get(),
  ]);

  const bucketMap = new Map<ParAgingBucket, ParBucketSummary>();
  for (const bucket of PAR_BUCKET_ORDER) {
    bucketMap.set(bucket, {
      bucket,
      rateBps: PAR_RATE_BPS[bucket],
      contractCount: 0,
      grossPrincipalMinor: 0n,
      requiredProvisionMinor: 0n,
      bookedAllowanceMinor: 0n,
    });
  }

  let totalActiveContracts = 0;
  let totalGrossPrincipalMinor = 0n;
  let totalRequiredProvisionMinor = 0n;
  let totalBookedSubledgerAllowanceMinor = 0n;

  for (const doc of contractsSnap.docs) {
    const c = doc.data() as MurabahaContractDoc;
    const statusStr = c.status as string;
    if (statusStr !== "ACTIVE" && statusStr !== "OVERDUE") {
      continue;
    }

    const dpd = typeof c.daysPastDue === "number" ? c.daysPastDue : 0;
    const bucket = classifyParBucket(dpd);
    const rateBps = PAR_RATE_BPS[bucket];
    const principalMinor = parseMinorString(c.outstandingPrincipalMinor);
    const bookedAllowance = parseMinorString(c.currentAllowanceMinor);
    const requiredProvision = mulDivRoundHalfUp(
      principalMinor,
      BigInt(rateBps),
      10000n
    );

    const summary = bucketMap.get(bucket)!;
    summary.contractCount += 1;
    summary.grossPrincipalMinor += principalMinor;
    summary.requiredProvisionMinor += requiredProvision;
    summary.bookedAllowanceMinor += bookedAllowance;

    totalActiveContracts += 1;
    totalGrossPrincipalMinor += principalMinor;
    totalRequiredProvisionMinor += requiredProvision;
    totalBookedSubledgerAllowanceMinor += bookedAllowance;
  }

  let glAllowance1310Minor = 0n;
  for (const doc of glSnap.docs) {
    const g = doc.data() as GlBalanceDoc;
    if (g.glCode === "1310" && g.assetCode === "USD") {
      glAllowance1310Minor +=
        parseMinorString(g.creditTotalMinor) -
        parseMinorString(g.debitTotalMinor);
    }
  }

  const allowanceVarianceMinor =
    glAllowance1310Minor - totalBookedSubledgerAllowanceMinor;

  return {
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    businessDate: ctx.businessDate,
    officeScope: scope,
    generatedAtIso: ctx.nowIso || new Date().toISOString(),
    assetCode: "USD",
    buckets: PAR_BUCKET_ORDER.map((b) => bucketMap.get(b)!),
    totalActiveContracts,
    totalGrossPrincipalMinor,
    totalRequiredProvisionMinor,
    totalBookedSubledgerAllowanceMinor,
    glAllowance1310Minor,
    allowanceVarianceMinor,
    allowanceReconciled: allowanceVarianceMinor === 0n,
  };
}
