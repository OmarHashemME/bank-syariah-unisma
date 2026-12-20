import "server-only";
import type { Firestore } from "firebase-admin/firestore";
import { getFirebaseAdmin, epochColFromCtx } from "@/lib/firebase-admin";
import type { ExecutionContext } from "@/lib/context";
import type { AssetCode } from "@/lib/money";
import type { GlBalanceDoc, NormalSide } from "@/modules/ledger/types";
import type { InventoryLotDoc } from "@/modules/procurement/types";
import type {
  MurabahaContractDoc,
  MurabahaInstallmentDoc,
} from "@/modules/contracts/murabaha-types";
import type { SalamContractDoc } from "@/modules/contracts/salam-types";
import type {
  AccountHoldDoc,
  DepositAccountDoc,
  TellerSessionDoc,
} from "@/modules/deposits/types";
import type {
  DistributionItemDoc,
  PoolPositionDoc,
} from "@/modules/pools/types";
import { validateReportRequest } from "./statements-service";
import type {
  ReconciliationAuditReport,
  ReconciliationRow,
  ReportOfficeScope,
} from "./types";

const SALAM_ACTIVE_STATUSES = new Set<string>([
  "ACTIVE",
  "PARTIALLY_DELIVERED",
  "EXTENDED",
  "DEFAULTED",
]);

function resolveDb(dbOverride?: Firestore): Firestore {
  return dbOverride ?? getFirebaseAdmin().db;
}

function toBigInt(val: string | undefined | null): bigint {
  if (!val) return 0n;
  return BigInt(val);
}

function absBigInt(val: bigint): bigint {
  return val < 0n ? -val : val;
}

function glKey(glCode: string, assetCode: AssetCode): string {
  return `${glCode}__${assetCode}`;
}

async function queryByScope(
  db: Firestore,
  ctx: ExecutionContext,
  colName: string,
  officeScope: ReportOfficeScope
) {
  const ref = epochColFromCtx(db, ctx, colName);
  // Single-field query ONLY — zero composite Firestore indexes required.
  return officeScope === "ALL"
    ? ref.get()
    : ref.where("officeId", "==", officeScope).get();
}

function buildRow(params: {
  rowNumber: number;
  checkCode: string;
  label: string;
  glCode: string;
  assetCode: AssetCode;
  normalSide: NormalSide;
  subledgerSource: string;
  glBalanceMinor: bigint;
  subledgerTotalMinor: bigint;
  extraPassed?: boolean;
  note?: string | null;
}): ReconciliationRow {
  const varianceMinor = params.glBalanceMinor - params.subledgerTotalMinor;
  const absVarianceMinor = absBigInt(varianceMinor);
  const passed =
    varianceMinor === 0n &&
    (params.extraPassed === undefined ? true : params.extraPassed);
  return {
    rowNumber: params.rowNumber,
    checkCode: params.checkCode,
    label: params.label,
    glCode: params.glCode,
    assetCode: params.assetCode,
    normalSide: params.normalSide,
    subledgerSource: params.subledgerSource,
    glBalanceMinor: params.glBalanceMinor,
    subledgerTotalMinor: params.subledgerTotalMinor,
    varianceMinor,
    absVarianceMinor,
    passed,
    note: params.note ?? null,
  };
}

/**
 * 16-Row Sub-Ledger vs GL Zero-Variance Reconciliation Suite.
 * Applies the IDENTICAL officeScope filter to BOTH gl_balances and every sub-ledger collection.
 * Zero composite indexes, pure BigInt arithmetic, zero floats.
 */
export async function runReconciliationAudit(
  ctx: ExecutionContext,
  officeScope: ReportOfficeScope = ctx.officeId,
  dbOverride?: Firestore
): Promise<ReconciliationAuditReport> {
  const scope = (officeScope || ctx.officeId).trim();
  validateReportRequest({ officeScope: scope });

  const db = resolveDb(dbOverride);

  const [
    glSnap,
    invSnap,
    mrbContractSnap,
    mrbInstSnap,
    salamSnap,
    depositSnap,
    holdSnap,
    tellerSnap,
    poolPosSnap,
    distItemSnap,
  ] = await Promise.all([
    queryByScope(db, ctx, "gl_balances", scope),
    queryByScope(db, ctx, "inventory_lots", scope),
    queryByScope(db, ctx, "murabaha_contracts", scope),
    queryByScope(db, ctx, "murabaha_installments", scope),
    queryByScope(db, ctx, "salam_contracts", scope),
    queryByScope(db, ctx, "deposit_accounts", scope),
    queryByScope(db, ctx, "account_holds", scope),
    queryByScope(db, ctx, "teller_sessions", scope),
    queryByScope(db, ctx, "pool_positions", scope),
    queryByScope(db, ctx, "distribution_items", scope),
  ]);

  // Aggregate GL debit/credit totals by (glCode, assetCode)
  const glTotals = new Map<string, { debit: bigint; credit: bigint }>();
  for (const doc of glSnap.docs) {
    const g = doc.data() as GlBalanceDoc;
    const key = glKey(g.glCode, g.assetCode);
    const d = toBigInt(g.debitTotalMinor);
    const c = toBigInt(g.creditTotalMinor);
    const cur = glTotals.get(key);
    if (cur) {
      cur.debit += d;
      cur.credit += c;
    } else {
      glTotals.set(key, { debit: d, credit: c });
    }
  }

  const getGlNet = (
    glCode: string,
    assetCode: AssetCode,
    side: NormalSide
  ): bigint => {
    const entry = glTotals.get(glKey(glCode, assetCode));
    if (!entry) return 0n;
    return side === "DEBIT"
      ? entry.debit - entry.credit
      : entry.credit - entry.debit;
  };

  // 1 & 2. Inventory Lots (1410 PROCUREMENT, 1420 SALAM_DELIVERY)
  let subInvProcMinor = 0n;
  let subInvSalamMinor = 0n;
  for (const doc of invSnap.docs) {
    const lot = doc.data() as InventoryLotDoc;
    const cost = toBigInt(lot.totalCostMinor);
    if (lot.sourceType === "PROCUREMENT") {
      subInvProcMinor += cost;
    } else if (lot.sourceType === "SALAM_DELIVERY") {
      subInvSalamMinor += cost;
    }
  }

  // 3, 4, 16, & Allowance. Murabaha Contracts
  let subMrbPrinMinor = 0n;
  let subMrbUnearnedMinor = 0n;
  let subMrbOverpayMinor = 0n;
  let subMrbAllowanceMinor = 0n;
  const activeMrbContractIds = new Set<string>();
  for (const doc of mrbContractSnap.docs) {
    const c = doc.data() as MurabahaContractDoc;
    const statusStr = c.status as string;
    const isActiveOrOverdue =
      statusStr === "ACTIVE" || statusStr === "OVERDUE";
    if (isActiveOrOverdue) {
      activeMrbContractIds.add(c.contractId);
      subMrbPrinMinor += toBigInt(c.outstandingPrincipalMinor);
      subMrbUnearnedMinor += toBigInt(c.unaccruedMarginMinor);
      subMrbAllowanceMinor += toBigInt(c.currentAllowanceMinor);
    }
    subMrbOverpayMinor += toBigInt(c.overpaymentSuspenseMinor);
  }

  // 5. Murabaha Deferred Margin Receivable (1215) across installments of active/overdue contracts
  let subMrbMarginRecvMinor = 0n;
  for (const doc of mrbInstSnap.docs) {
    const inst = doc.data() as MurabahaInstallmentDoc;
    if (!activeMrbContractIds.has(inst.contractId)) continue;
    if (inst.status === "SUPERSEDED_RESCHEDULE") continue;
    const remainingMargin =
      toBigInt(inst.marginDueMinor) -
      toBigInt(inst.paidMarginMinor) -
      toBigInt(inst.waivedIbraMarginMinor) -
      toBigInt(inst.writtenOffMarginMinor);
    if (remainingMargin > 0n) {
      subMrbMarginRecvMinor += remainingMargin;
    }
  }

  // 6 & 7. Salam Contracts (1220 Advance USD, 1225 Spec SPEC_UNIT)
  let subSalamAdvMinor = 0n;
  let subSalamSpecMinor = 0n;
  for (const doc of salamSnap.docs) {
    const s = doc.data() as SalamContractDoc;
    if (!SALAM_ACTIVE_STATUSES.has(s.status)) continue;
    subSalamAdvMinor +=
      toBigInt(s.totalAdvanceMinor) -
      toBigInt(s.settledAdvanceMinor) -
      toBigInt(s.refundedAdvanceMinor) -
      toBigInt(s.writtenOffAdvanceMinor);
    subSalamSpecMinor +=
      toBigInt(s.contractedQtyMinor) -
      toBigInt(s.deliveredQtyMinor) -
      toBigInt(s.cancelledQtyMinor);
  }

  // 8 & 9. Deposits (2110 USD, 2120 GOLD_G)
  // Note: Placing a hold debits 2110/2120 and credits 2130, so 2110/2120 equal SUM(availableBalanceMinor).
  let subDepUsdMinor = 0n;
  let subDepGoldMinor = 0n;
  for (const doc of depositSnap.docs) {
    const d = doc.data() as DepositAccountDoc;
    const avail = toBigInt(d.availableBalanceMinor);
    if (d.assetCode === "USD") {
      subDepUsdMinor += avail;
    } else if (d.assetCode === "GOLD_G") {
      subDepGoldMinor += avail;
    }
  }

  // 10. Account Holds (2130 USD + GOLD_G verification)
  let subHoldsUsdMinor = 0n;
  let subHoldsGoldMinor = 0n;
  for (const doc of holdSnap.docs) {
    const h = doc.data() as AccountHoldDoc;
    if (h.status !== "ACTIVE" && h.status !== "PARTIALLY_RELEASED") continue;
    const rem = toBigInt(h.remainingAmountMinor);
    if (h.assetCode === "USD") {
      subHoldsUsdMinor += rem;
    } else if (h.assetCode === "GOLD_G") {
      subHoldsGoldMinor += rem;
    }
  }

  // 11. Open Teller Sessions (1120 USD)
  let subTellerUsdMinor = 0n;
  for (const doc of tellerSnap.docs) {
    const t = doc.data() as TellerSessionDoc;
    if (t.status === "OPEN") {
      subTellerUsdMinor += toBigInt(t.expectedCashMinor);
    }
  }

  // 12 & 13. Pool Positions (3110 DST_MUDHARABAH, 3210 MEMBER_SHARES)
  let subDstPoolMinor = 0n;
  let subEqSharesMinor = 0n;
  for (const doc of poolPosSnap.docs) {
    const p = doc.data() as PoolPositionDoc;
    if (p.status !== "ACTIVE") continue;
    const principal = toBigInt(p.principalMinor);
    if (p.poolType === "DST_MUDHARABAH") {
      subDstPoolMinor += principal;
    } else if (p.poolType === "MEMBER_SHARES") {
      subEqSharesMinor += principal;
    }
  }

  // 14. Distribution Clearing Items (2230 USD, INITIATED | FAILED)
  let subDistClearingMinor = 0n;
  for (const doc of distItemSnap.docs) {
    const item = doc.data() as DistributionItemDoc;
    if (item.status === "INITIATED" || item.status === "FAILED") {
      subDistClearingMinor += toBigInt(item.payoutMinor);
    }
  }

  // Cross-checks
  const glSpecControl1225Minor = getGlNet("1225", "SPEC_UNIT", "DEBIT");
  const glSpecMemo9210Minor = getGlNet("9210", "SPEC_UNIT", "CREDIT");
  const salamSpecMemoVariance = glSpecControl1225Minor - glSpecMemo9210Minor;

  const glHoldGoldMinor = getGlNet("2130", "GOLD_G", "CREDIT");
  const goldHoldVariance = glHoldGoldMinor - subHoldsGoldMinor;

  const vaultGoldMinor = getGlNet("1110", "GOLD_G", "DEBIT");
  const custodyGoldMinor = getGlNet("2120", "GOLD_G", "CREDIT");
  const openingContraGoldMinor = getGlNet("1930", "GOLD_G", "CREDIT");
  const goldExactClosureDeltaMinor =
    vaultGoldMinor - (custodyGoldMinor + glHoldGoldMinor + openingContraGoldMinor);
  const goldReserveCoverageOk =
    vaultGoldMinor >= custodyGoldMinor &&
    vaultGoldMinor === custodyGoldMinor + glHoldGoldMinor + openingContraGoldMinor;

  const bridgeUsdMinor = getGlNet("1910", "USD", "DEBIT");
  const bridgeGoldMinor = getGlNet("1910", "GOLD_G", "DEBIT");
  const bridgeSpecMinor = getGlNet("1910", "SPEC_UNIT", "DEBIT");
  const bridgeAllZero =
    bridgeUsdMinor === 0n && bridgeGoldMinor === 0n && bridgeSpecMinor === 0n;

  // Assemble the exact 16 reconciliation rows
  const rows: ReconciliationRow[] = [
    buildRow({
      rowNumber: 1,
      checkCode: "RECON_INV_PROC",
      label: "Warehouse Inventory (Procurement)",
      glCode: "1410",
      assetCode: "USD",
      normalSide: "DEBIT",
      subledgerSource: "inventory_lots[sourceType=PROCUREMENT].totalCostMinor",
      glBalanceMinor: getGlNet("1410", "USD", "DEBIT"),
      subledgerTotalMinor: subInvProcMinor,
    }),
    buildRow({
      rowNumber: 2,
      checkCode: "RECON_INV_SALAM",
      label: "Salam Delivered Inventory",
      glCode: "1420",
      assetCode: "USD",
      normalSide: "DEBIT",
      subledgerSource:
        "inventory_lots[sourceType=SALAM_DELIVERY].totalCostMinor",
      glBalanceMinor: getGlNet("1420", "USD", "DEBIT"),
      subledgerTotalMinor: subInvSalamMinor,
    }),
    buildRow({
      rowNumber: 3,
      checkCode: "RECON_MRB_PRIN",
      label: "Murabaha Principal Receivable",
      glCode: "1210",
      assetCode: "USD",
      normalSide: "DEBIT",
      subledgerSource:
        "murabaha_contracts[ACTIVE|OVERDUE].outstandingPrincipalMinor",
      glBalanceMinor: getGlNet("1210", "USD", "DEBIT"),
      subledgerTotalMinor: subMrbPrinMinor,
    }),
    buildRow({
      rowNumber: 4,
      checkCode: "RECON_MRB_UNEARNED",
      label: "Unearned Murabaha Deferred Margin",
      glCode: "2310",
      assetCode: "USD",
      normalSide: "CREDIT",
      subledgerSource:
        "murabaha_contracts[ACTIVE|OVERDUE].unaccruedMarginMinor",
      glBalanceMinor: getGlNet("2310", "USD", "CREDIT"),
      subledgerTotalMinor: subMrbUnearnedMinor,
    }),
    buildRow({
      rowNumber: 5,
      checkCode: "RECON_MRB_MARGIN_RECV",
      label: "Murabaha Deferred Margin Receivable",
      glCode: "1215",
      assetCode: "USD",
      normalSide: "DEBIT",
      subledgerSource:
        "murabaha_installments[ACTIVE|OVERDUE].(marginDue-paid-waived-writtenOff)",
      glBalanceMinor: getGlNet("1215", "USD", "DEBIT"),
      subledgerTotalMinor: subMrbMarginRecvMinor,
    }),
    buildRow({
      rowNumber: 6,
      checkCode: "RECON_SALAM_ADV",
      label: "Salam Capital Advance Receivable",
      glCode: "1220",
      assetCode: "USD",
      normalSide: "DEBIT",
      subledgerSource:
        "salam_contracts[ACTIVE|PARTIALLY_DELIVERED|EXTENDED|DEFAULTED].remainingAdvance",
      glBalanceMinor: getGlNet("1220", "USD", "DEBIT"),
      subledgerTotalMinor: subSalamAdvMinor,
    }),
    buildRow({
      rowNumber: 7,
      checkCode: "RECON_SALAM_SPEC",
      label: "Salam Commodity Spec Delivery Control",
      glCode: "1225",
      assetCode: "SPEC_UNIT",
      normalSide: "DEBIT",
      subledgerSource:
        "salam_contracts[active].(contracted-delivered-cancelled) & GL(9210)",
      glBalanceMinor: glSpecControl1225Minor,
      subledgerTotalMinor: subSalamSpecMinor,
      extraPassed: salamSpecMemoVariance === 0n,
      note:
        salamSpecMemoVariance === 0n
          ? `1225 matches 9210 memo (${glSpecMemo9210Minor.toString(10)})`
          : `1225 vs 9210 mismatch: ${salamSpecMemoVariance.toString(10)}`,
    }),
    buildRow({
      rowNumber: 8,
      checkCode: "RECON_DEP_USD",
      label: "Wadiah Demand Deposits Control (USD)",
      glCode: "2110",
      assetCode: "USD",
      normalSide: "CREDIT",
      subledgerSource: "deposit_accounts[USD].availableBalanceMinor",
      glBalanceMinor: getGlNet("2110", "USD", "CREDIT"),
      subledgerTotalMinor: subDepUsdMinor,
    }),
    buildRow({
      rowNumber: 9,
      checkCode: "RECON_DEP_GOLD",
      label: "Customer Gold Custody Liability (GOLD_G)",
      glCode: "2120",
      assetCode: "GOLD_G",
      normalSide: "CREDIT",
      subledgerSource: "deposit_accounts[GOLD_G].availableBalanceMinor",
      glBalanceMinor: custodyGoldMinor,
      subledgerTotalMinor: subDepGoldMinor,
    }),
    buildRow({
      rowNumber: 10,
      checkCode: "RECON_HOLDS",
      label: "Customer Earmarked Holds & Escrow",
      glCode: "2130",
      assetCode: "USD",
      normalSide: "CREDIT",
      subledgerSource:
        "account_holds[USD, ACTIVE|PARTIALLY_RELEASED].remainingAmountMinor (+GOLD_G check)",
      glBalanceMinor: getGlNet("2130", "USD", "CREDIT"),
      subledgerTotalMinor: subHoldsUsdMinor,
      extraPassed: goldHoldVariance === 0n,
      note:
        goldHoldVariance === 0n
          ? `GOLD_G holds matched (${subHoldsGoldMinor.toString(10)})`
          : `GOLD_G hold variance: ${goldHoldVariance.toString(10)}`,
    }),
    buildRow({
      rowNumber: 11,
      checkCode: "RECON_TELLER",
      label: "Branch Teller Cash Drawers (OPEN)",
      glCode: "1120",
      assetCode: "USD",
      normalSide: "DEBIT",
      subledgerSource: "teller_sessions[OPEN].expectedCashMinor",
      glBalanceMinor: getGlNet("1120", "USD", "DEBIT"),
      subledgerTotalMinor: subTellerUsdMinor,
    }),
    buildRow({
      rowNumber: 12,
      checkCode: "RECON_DST_POOL",
      label: "Unrestricted Mudharabah Pool (DST)",
      glCode: "3110",
      assetCode: "USD",
      normalSide: "CREDIT",
      subledgerSource:
        "pool_positions[DST_MUDHARABAH, ACTIVE].principalMinor",
      glBalanceMinor: getGlNet("3110", "USD", "CREDIT"),
      subledgerTotalMinor: subDstPoolMinor,
    }),
    buildRow({
      rowNumber: 13,
      checkCode: "RECON_EQ_SHARES",
      label: "Paid-In Member Share Capital",
      glCode: "3210",
      assetCode: "USD",
      normalSide: "CREDIT",
      subledgerSource: "pool_positions[MEMBER_SHARES, ACTIVE].principalMinor",
      glBalanceMinor: getGlNet("3210", "USD", "CREDIT"),
      subledgerTotalMinor: subEqSharesMinor,
    }),
    buildRow({
      rowNumber: 14,
      checkCode: "RECON_DIST_CLEARING",
      label: "Profit & Dividend Distribution Clearing",
      glCode: "2230",
      assetCode: "USD",
      normalSide: "CREDIT",
      subledgerSource:
        "distribution_items[INITIATED|FAILED].payoutMinor",
      glBalanceMinor: getGlNet("2230", "USD", "CREDIT"),
      subledgerTotalMinor: subDistClearingMinor,
    }),
    buildRow({
      rowNumber: 15,
      checkCode: "RECON_BRIDGE_ZERO",
      label: "Multi-Asset Conversion Bridge (All Zero)",
      glCode: "1910",
      assetCode: "USD",
      normalSide: "DEBIT",
      subledgerSource: "GL(1910) across USD, GOLD_G, SPEC_UNIT must equal 0",
      glBalanceMinor: bridgeUsdMinor,
      subledgerTotalMinor: 0n,
      extraPassed: bridgeAllZero,
      note: bridgeAllZero
        ? "USD=0, GOLD_G=0, SPEC_UNIT=0"
        : `USD=${bridgeUsdMinor.toString(10)}, GOLD_G=${bridgeGoldMinor.toString(10)}, SPEC_UNIT=${bridgeSpecMinor.toString(10)}`,
    }),
    buildRow({
      rowNumber: 16,
      checkCode: "RECON_MRB_OVERPAY",
      label: "Murabaha Overpayment Suspense",
      glCode: "2140",
      assetCode: "USD",
      normalSide: "CREDIT",
      subledgerSource: "murabaha_contracts.overpaymentSuspenseMinor",
      glBalanceMinor: getGlNet("2140", "USD", "CREDIT"),
      subledgerTotalMinor: subMrbOverpayMinor,
    }),
  ];

  // Supplemental contra-asset allowance check (1310 USD CREDIT)
  const lossAllowanceSubledgerCheck = buildRow({
    rowNumber: 17,
    checkCode: "RECON_MRB_ALLOWANCE",
    label: "Allowance for Impairment Losses (Contra-Asset)",
    glCode: "1310",
    assetCode: "USD",
    normalSide: "CREDIT",
    subledgerSource:
      "murabaha_contracts[ACTIVE|OVERDUE].currentAllowanceMinor",
    glBalanceMinor: getGlNet("1310", "USD", "CREDIT"),
    subledgerTotalMinor: subMrbAllowanceMinor,
  });

  let maxAbsVarianceMinor = lossAllowanceSubledgerCheck.absVarianceMinor;
  let passedCount = 0;
  for (const r of rows) {
    if (r.absVarianceMinor > maxAbsVarianceMinor) {
      maxAbsVarianceMinor = r.absVarianceMinor;
    }
    if (r.passed) {
      passedCount += 1;
    }
  }
  const absGoldHold = absBigInt(goldHoldVariance);
  if (absGoldHold > maxAbsVarianceMinor) {
    maxAbsVarianceMinor = absGoldHold;
  }
  const absSpecMemo = absBigInt(salamSpecMemoVariance);
  if (absSpecMemo > maxAbsVarianceMinor) {
    maxAbsVarianceMinor = absSpecMemo;
  }
  const absBridgeGold = absBigInt(bridgeGoldMinor);
  if (absBridgeGold > maxAbsVarianceMinor) {
    maxAbsVarianceMinor = absBridgeGold;
  }
  const absBridgeSpec = absBigInt(bridgeSpecMinor);
  if (absBridgeSpec > maxAbsVarianceMinor) {
    maxAbsVarianceMinor = absBridgeSpec;
  }

  const allPassed =
    passedCount === rows.length &&
    lossAllowanceSubledgerCheck.passed &&
    goldHoldVariance === 0n &&
    salamSpecMemoVariance === 0n &&
    bridgeAllZero &&
    goldReserveCoverageOk;

  return {
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    businessDate: ctx.businessDate,
    officeScope: scope,
    generatedAtIso: ctx.nowIso || new Date().toISOString(),
    rows,
    passedCount,
    totalCount: rows.length,
    maxAbsVarianceMinor,
    allPassed,
    lossAllowanceSubledgerCheck,
    goldHoldEscrowCheck: {
      glHoldGoldMinor,
      subledgerHoldGoldMinor: subHoldsGoldMinor,
      varianceMinor: goldHoldVariance,
      passed: goldHoldVariance === 0n,
    },
    salamSpecMemoCheck: {
      glSpecControl1225Minor,
      glSpecMemo9210Minor,
      varianceMinor: salamSpecMemoVariance,
      passed: salamSpecMemoVariance === 0n,
    },
    goldReserveCoverageOk,
    goldReserveDetail: {
      vaultGoldMinor,
      custodyGoldMinor,
      holdEscrowGoldMinor: glHoldGoldMinor,
      openingContraGoldMinor,
      coverageOk: goldReserveCoverageOk,
      exactClosureDeltaMinor: goldExactClosureDeltaMinor,
    },
    bridgeMultiAssetCheck: {
      usdMinor: bridgeUsdMinor,
      goldMinor: bridgeGoldMinor,
      specMinor: bridgeSpecMinor,
      allZero: bridgeAllZero,
    },
  };
}
