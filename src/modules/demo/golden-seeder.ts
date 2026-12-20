import "server-only";
import type { Firestore } from "firebase-admin/firestore";
import {
  DEFAULT_TENANT_ID,
  rotateDemoEpoch,
  type ExecutionContext,
} from "@/lib/context";
import { BankingError } from "@/lib/errors";
import type { AssetCode } from "@/lib/money";
import { seedDefaultProductMappings } from "@/modules/accounting/product-gl.service";
import {
  approveCommand,
  dispatchCommand,
  verifyAuditHashChain,
} from "@/modules/governance/command-pipeline";
import { seedMakerCheckerConfigs } from "@/modules/governance/maker-checker-config";
import { seedCanonicalCoa } from "@/modules/ledger/coa-service";
import { seedDefaultOffices } from "@/modules/parties/office-service";
import { runReconciliationAudit } from "@/modules/reporting/reconciliation-service";
import {
  buildIncomeStatementReport,
  buildShariaBalanceSheetReport,
  buildTrialBalanceReport,
  validateReportRequest,
} from "@/modules/reporting/statements-service";
import type { ReportOfficeScope } from "@/modules/reporting/types";
import type { GoldenSeedSummary, InvariantsHealthReport } from "./types";

const GOLDEN_OFFICE_ID = "HO-001";

function buildDualCtx(
  base: {
    tenantId: string;
    epochId: string;
    epochSeq: number;
    businessDate: string;
    cobDate: string;
    dateEpoch: number;
  },
  actorId: "maker_omar" | "checker_sarah",
  role: "MAKER" | "CHECKER"
): ExecutionContext {
  return {
    tenantId: base.tenantId,
    epochId: base.epochId,
    epochSeq: base.epochSeq,
    businessDate: base.businessDate,
    cobDate: base.cobDate,
    dateEpoch: base.dateEpoch,
    dayStatus: "OPEN",
    allowNeutralComparisonMode: false,
    actorId,
    role,
    officeId: GOLDEN_OFFICE_ID,
    requestId: `golden-seed-${base.epochId}-${actorId}`,
    nowIso: new Date().toISOString(),
  };
}

/**
 * Dispatches a domain command via ctxMaker.
 * If the command is staged for 4-eyes Maker-Checker approval (AWAITING_APPROVAL),
 * immediately approves it via ctxChecker (strict dual-actor separation).
 */
async function dispatchAndAutoApprove<TResult>(
  ctxMaker: ExecutionContext,
  ctxChecker: ExecutionContext,
  commandKey: string,
  payload: unknown,
  opts: { idempotencyKey: string; amountMinor?: bigint; assetCode?: AssetCode }
): Promise<TResult> {
  const dispatched = await dispatchCommand<unknown, TResult>(
    ctxMaker,
    commandKey,
    payload,
    opts
  );
  if (dispatched.status === "AWAITING_APPROVAL") {
    const approved = await approveCommand<TResult>(
      ctxChecker,
      dispatched.commandId
    );
    return approved.result;
  }
  if (dispatched.result === undefined) {
    throw new BankingError(
      "SEED_COMMAND_EMPTY_RESULT",
      500,
      `Command ${commandKey} (${dispatched.commandId}) completed with empty result.`
    );
  }
  return dispatched.result;
}

/**
 * Reads all live reports + SHA-256 audit hash-chain integrity for the given epoch and office scope.
 * Pure BigInt arithmetic; zero composite Firestore indexes; zero mutations.
 */
export async function runInvariantsCheck(
  ctx: ExecutionContext,
  officeScope: ReportOfficeScope = "ALL",
  dbOverride?: Firestore
): Promise<InvariantsHealthReport> {
  const scope = (officeScope || "ALL").trim();
  validateReportRequest({ officeScope: scope });

  const [reconciliation, trialBalance, balanceSheet, incomeStatement, auditChain] =
    await Promise.all([
      runReconciliationAudit(ctx, scope, dbOverride),
      buildTrialBalanceReport(ctx, scope, dbOverride),
      buildShariaBalanceSheetReport(ctx, scope, dbOverride),
      buildIncomeStatementReport(ctx, scope, dbOverride),
      verifyAuditHashChain(ctx, dbOverride),
    ]);

  const getTbDelta = (asset: AssetCode): bigint => {
    const section = trialBalance.sections.find((s) => s.assetCode === asset);
    return section ? section.deltaMinor : 0n;
  };

  const tbUsd = getTbDelta("USD");
  const tbGold = getTbDelta("GOLD_G");
  const tbSpec = getTbDelta("SPEC_UNIT");

  // Recognized Murabaha margin income is GL 4110 (USD, CREDIT-normal) under incomeTree (4000).
  const findIncomeGlNet = (glCode: string): bigint => {
    const stack = incomeStatement.incomeTree
      ? [incomeStatement.incomeTree]
      : [];
    while (stack.length > 0) {
      const node = stack.pop()!;
      if (node.glCode === glCode) {
        return node.ownNetBalanceMinor;
      }
      for (const child of node.children) {
        stack.push(child);
      }
    }
    return 0n;
  };

  const recognizedMarginUsd = findIncomeGlNet("4110");
  const lossAllowanceVarianceUsd =
    reconciliation.lossAllowanceSubledgerCheck.varianceMinor;

  const goldReserveCoverageOk =
    reconciliation.goldReserveCoverageOk &&
    balanceSheet.multiAssetSchedule.goldReserveCoverageOk;
  const goldExactClosureDelta =
    reconciliation.goldReserveDetail.exactClosureDeltaMinor;
  const salamSpecClosureDelta =
    balanceSheet.multiAssetSchedule.salamSpecClosureDeltaMinor;
  const salamBridgeResidualUsd = reconciliation.bridgeMultiAssetCheck.usdMinor;
  const charityPoolBalanceUsd =
    incomeStatement.charityFundsStatement.totalCharityFundsMinor;
  const charityExcludedFromIncome = incomeStatement.charityExcludedVerified;

  const ok =
    reconciliation.allPassed &&
    trialBalance.allAssetsBalanced &&
    balanceSheet.balanced &&
    charityExcludedFromIncome &&
    auditChain.valid &&
    goldReserveCoverageOk &&
    goldExactClosureDelta === 0n &&
    salamSpecClosureDelta === 0n &&
    salamBridgeResidualUsd === 0n &&
    lossAllowanceVarianceUsd === 0n;

  return {
    ok,
    status: ok ? "PASS" : "FAIL",
    epochId: ctx.epochId,
    officeScope: scope,
    businessDate: ctx.businessDate,
    auditRowsPassed: reconciliation.passedCount,
    totalAuditRows: reconciliation.totalCount,
    subledgerChecks: reconciliation.rows.map((row) => ({
      rowNumber: row.rowNumber,
      checkCode: row.checkCode,
      label: row.label,
      glCode: row.glCode,
      assetCode: row.assetCode,
      glBalanceMinor: row.glBalanceMinor.toString(10),
      subledgerTotalMinor: row.subledgerTotalMinor.toString(10),
      varianceMinor: row.varianceMinor.toString(10),
      passed: row.passed,
      note: row.note,
    })),
    maxVariance: reconciliation.maxAbsVarianceMinor,
    trialBalanceDeltaByAsset: {
      USD: tbUsd,
      GOLD_G: tbGold,
      SPEC_UNIT: tbSpec,
    },
    balanceSheetDeltaUsd: balanceSheet.balanceSheetDeltaMinor,
    goldReserveCoverageOk,
    goldExactClosureDelta,
    salamSpecClosureDelta,
    salamBridgeResidualUsd,
    charityPoolBalanceUsd,
    charityExcludedFromIncome,
    recognizedMarginUsd,
    lossAllowanceVarianceUsd,
    auditHashChainValid: auditChain.valid,
    auditEntriesChecked: auditChain.totalEntries,
    auditChainBrokenReason: auditChain.brokenReason,
    checkedAtIso: new Date().toISOString(),
  };
}

/**
 * Deterministic Golden-Path Demo Epoch Seeder (Zero-Fake-Ledger).
 * Rotates to a fresh epoch, seeds COA (70) + Product Mappings (8) + Offices + Maker-Checker configs,
 * executes all 7 operational steps strictly through dispatchCommand / approveCommand with
 * dual-actor ctxMaker (maker_omar) & ctxChecker (checker_sarah), leaves 1 Hamilton distribution
 * intentionally AWAITING_APPROVAL, and asserts zero-variance invariants across the entire core.
 */
export async function resetAndSeedGoldenEpoch(
  tenantId: string = DEFAULT_TENANT_ID,
  expectedEpochId?: string
): Promise<GoldenSeedSummary> {
  const rotation = await rotateDemoEpoch(tenantId, expectedEpochId);
  const epochSeq = Number(rotation.newEpochId.replace(/^ep_/, "")) || 1;
  const epochBase = {
    tenantId,
    epochId: rotation.newEpochId,
    epochSeq,
    businessDate: rotation.businessDate,
    cobDate: rotation.cobDate,
    dateEpoch: rotation.dateEpoch,
  };

  const ctxMaker = buildDualCtx(epochBase, "maker_omar", "MAKER");
  const ctxChecker = buildDualCtx(epochBase, "checker_sarah", "CHECKER");
  const keyPrefix = `golden-${rotation.newEpochId}`;

  // Bootstrap canonical master data (zero fake ledger balances or journals)
  const coaResult = await seedCanonicalCoa(ctxMaker);
  const productResult = await seedDefaultProductMappings(ctxMaker);
  const officeResult = await seedDefaultOffices(ctxMaker);
  await seedMakerCheckerConfigs(ctxMaker);

  // -------------------------------------------------------------------------
  // STEP 1: Create & activate 5 parties (unconditional 4-eyes supplier verify)
  // -------------------------------------------------------------------------
  const customerDefs = [
    {
      partyId: "PARTY_AMINA",
      partyType: "CUSTOMER" as const,
      legalName: "Amina Al-Zahrani",
      taxOrIdRef: "ID-AMINA-1001",
    },
    {
      partyId: "PARTY_BUDI",
      partyType: "CUSTOMER" as const,
      legalName: "Budi Santoso",
      taxOrIdRef: "ID-BUDI-1002",
    },
    {
      partyId: "PARTY_CITRA",
      partyType: "INVESTOR" as const,
      legalName: "Citra Wijaya",
      taxOrIdRef: "ID-CITRA-1003",
    },
    {
      partyId: "PARTY_TELLER_1",
      partyType: "STAFF" as const,
      legalName: "Ali Rahman (Teller)",
      taxOrIdRef: "ID-TELLER-1004",
    },
  ];

  for (const c of customerDefs) {
    await dispatchAndAutoApprove(
      ctxMaker,
      ctxChecker,
      "PARTY:CREATE",
      {
        partyId: c.partyId,
        officeId: GOLDEN_OFFICE_ID,
        partyType: c.partyType,
        legalName: c.legalName,
        taxOrIdRef: c.taxOrIdRef,
        solvencyStatus: "SOLVENT",
        activateImmediately: true,
      },
      { idempotencyKey: `${keyPrefix}:party:${c.partyId}` }
    );
  }

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "SUPPLIER:CREATE",
    {
      partyId: "PARTY_AGRO",
      officeId: GOLDEN_OFFICE_ID,
      legalName: "Agro Nusantara Trading Co.",
      taxOrIdRef: "TAX-AGRO-2001",
      tradeLicenseRef: "TL-2026-AGRO-01",
      settlementBankRef: "BANK-AGRO-001",
      allowedCommodityCategories: ["AUTOMOTIVE", "AGRICULTURE"],
    },
    { idempotencyKey: `${keyPrefix}:supplier:create:party_agro` }
  );

  // Strict 4-eyes supplier verification: created by ctxMaker, verified by ctxChecker
  await dispatchCommand(
    ctxChecker,
    "SUPPLIER:VERIFY",
    {
      partyId: "PARTY_AGRO",
      targetVerificationStatus: "VERIFIED",
      verificationNotes: "Golden epoch KYC & trade license verified by Checker.",
    },
    { idempotencyKey: `${keyPrefix}:supplier:verify:party_agro` }
  );

  // -------------------------------------------------------------------------
  // STEP 2: Fund Vault ($200,000 USD + 200.000g GOLD_G), allocate $25,000, open shift
  // -------------------------------------------------------------------------
  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "TELLER_VAULT:FUND_VAULT",
    {
      officeId: GOLDEN_OFFICE_ID,
      assetCode: "USD",
      amountMinor: "20000000", // $200,000.00
      note: "Golden epoch initial USD vault funding",
    },
    {
      idempotencyKey: `${keyPrefix}:vault:fund-usd`,
      amountMinor: 20000000n,
      assetCode: "USD",
    }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "TELLER_VAULT:FUND_VAULT",
    {
      officeId: GOLDEN_OFFICE_ID,
      assetCode: "GOLD_G",
      amountMinor: "200000", // 200.000 g
      note: "Golden epoch initial GOLD_G bullion vault funding",
    },
    {
      idempotencyKey: `${keyPrefix}:vault:fund-gold`,
      amountMinor: 200000n,
      assetCode: "GOLD_G",
    }
  );

  const shiftId = `SHIFT-${rotation.newEpochId.toUpperCase()}-T1`;
  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "TELLER_SHIFT:OPEN",
    {
      officeId: GOLDEN_OFFICE_ID,
      tellerUserId: "teller_ali",
      isFullDay: true,
      sessionId: shiftId,
    },
    { idempotencyKey: `${keyPrefix}:teller:open-shift` }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "TELLER_VAULT:ALLOCATE",
    {
      sessionId: shiftId,
      amountMinor: "2500000", // $25,000.00
      note: "Golden epoch opening drawer allocation",
    },
    {
      idempotencyKey: `${keyPrefix}:teller:allocate`,
      amountMinor: 2500000n,
      assetCode: "USD",
    }
  );

  // -------------------------------------------------------------------------
  // STEP 3: Procurement PO (10.000 SKU-MOTO-150, $15,000) -> Approve -> Receive -> Settle
  // -------------------------------------------------------------------------
  const poId = `PO-${rotation.newEpochId.toUpperCase()}-001`;
  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "PROCUREMENT_PO:CREATE",
    {
      poId,
      supplierPartyId: "PARTY_AGRO",
      sku: "SKU-MOTO-150",
      batchId: "BATCH-001",
      itemName: "Commuter Motorcycle 150cc",
      warehouseId: "WH-HO-01",
      orderedQtyMinor: "10000", // 10.000 units
      unitCostMinor: "150000", // $1,500.00 / unit
      orderedTotalCostMinor: "1500000", // $15,000.00
      submitForApproval: true,
    },
    {
      idempotencyKey: `${keyPrefix}:po:create`,
      amountMinor: 1500000n,
      assetCode: "USD",
    }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "PROCUREMENT_PO:APPROVE",
    {
      poId,
      decision: "APPROVE",
      reason: "Golden epoch procurement approved",
    },
    { idempotencyKey: `${keyPrefix}:po:approve` }
  );

  const grnResult = await dispatchAndAutoApprove<{
    lot: { lotId: string };
  }>(
    ctxMaker,
    ctxChecker,
    "PROCUREMENT_PO:RECEIVE_GOODS",
    {
      poId,
      acceptedQtyMinor: "10000", // 10.000 units
      rejectedQtyMinor: "0",
    },
    { idempotencyKey: `${keyPrefix}:po:receive` }
  );
  const motoLotId = grnResult.lot.lotId;

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "PROCUREMENT_PO:SETTLE_SUPPLIER",
    {
      poId,
      amountMinor: "1500000", // $15,000.00
      paymentType: "CASH_VAULT",
    },
    {
      idempotencyKey: `${keyPrefix}:po:settle`,
      amountMinor: 1500000n,
      assetCode: "USD",
    }
  );

  // -------------------------------------------------------------------------
  // STEP 4: Open 3 USD Wadiah + 1 Gold Custody -> Deposits -> $500 Hold -> 25g Gold Deposit
  // -------------------------------------------------------------------------
  const aminaUsdId = `ACC-${rotation.newEpochId.toUpperCase()}-AMINA-USD`;
  const budiUsdId = `ACC-${rotation.newEpochId.toUpperCase()}-BUDI-USD`;
  const citraUsdId = `ACC-${rotation.newEpochId.toUpperCase()}-CITRA-USD`;
  const aminaGoldId = `ACC-${rotation.newEpochId.toUpperCase()}-AMINA-GLD`;

  for (const acc of [
    { accountId: aminaUsdId, partyId: "PARTY_AMINA", productCode: "WAD-USD-01" },
    { accountId: budiUsdId, partyId: "PARTY_BUDI", productCode: "WAD-USD-01" },
    { accountId: citraUsdId, partyId: "PARTY_CITRA", productCode: "WAD-USD-01" },
    { accountId: aminaGoldId, partyId: "PARTY_AMINA", productCode: "GLD-CUST-01" },
  ]) {
    await dispatchAndAutoApprove(
      ctxMaker,
      ctxChecker,
      "DEPOSIT:OPEN",
      {
        accountId: acc.accountId,
        officeId: GOLDEN_OFFICE_ID,
        partyId: acc.partyId,
        productCode: acc.productCode,
        initialApprovalRequired: false,
      },
      { idempotencyKey: `${keyPrefix}:dep:open:${acc.accountId}` }
    );
  }

  for (const dep of [
    { accountId: aminaUsdId, amountMinor: "500000", note: "Amina opening deposit ($5,000)" },
    { accountId: budiUsdId, amountMinor: "300000", note: "Budi opening deposit ($3,000)" },
    { accountId: citraUsdId, amountMinor: "200000", note: "Citra opening deposit ($2,000)" },
  ]) {
    await dispatchAndAutoApprove(
      ctxMaker,
      ctxChecker,
      "DEPOSIT:TX",
      {
        accountId: dep.accountId,
        txType: "CASH_DEPOSIT",
        amountMinor: dep.amountMinor,
        tellerSessionId: shiftId,
        note: dep.note,
      },
      {
        idempotencyKey: `${keyPrefix}:dep:tx:${dep.accountId}`,
        amountMinor: BigInt(dep.amountMinor),
        assetCode: "USD",
      }
    );
  }

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "DEPOSIT:PLACE_HOLD",
    {
      accountId: aminaUsdId,
      amountMinor: "50000", // $500.00
      reason: "Golden epoch earmarked Murabaha security hold",
    },
    {
      idempotencyKey: `${keyPrefix}:dep:hold:amina`,
      amountMinor: 50000n,
      assetCode: "USD",
    }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "DEPOSIT:TX",
    {
      accountId: aminaGoldId,
      txType: "VAULT_BULLION_DEPOSIT",
      amountMinor: "25000", // 25.000 g GOLD_G
      note: "Amina 25.000g gold custody deposit",
    },
    {
      idempotencyKey: `${keyPrefix}:dep:tx:amina-gold`,
      amountMinor: 25000n,
      assetCode: "GOLD_G",
    }
  );

  // -------------------------------------------------------------------------
  // STEP 5: Murabaha (1.000 SKU-MOTO-150, $1,500 + $300 margin, 6 installments)
  //         -> Day-0 $50 Accrual -> $200 Partial Repay -> $25 TAZIR_CHARITY
  // -------------------------------------------------------------------------
  const mrbResult = await dispatchAndAutoApprove<{ contractId: string }>(
    ctxMaker,
    ctxChecker,
    "MURABAHA_CONTRACT:EXECUTE",
    {
      officeId: GOLDEN_OFFICE_ID,
      partyId: "PARTY_AMINA",
      lotId: motoLotId,
      skuId: "SKU-MOTO-150",
      qtyMinor: "1000", // 1.000 unit ($1,500 cost)
      marginMinor: "30000", // $300.00 margin
      installmentCount: 6,
      firstDueDate: "2026-02-15",
      note: "Golden epoch retail Murabaha financing",
    },
    {
      idempotencyKey: `${keyPrefix}:mrb:execute`,
      amountMinor: 180000n,
      assetCode: "USD",
    }
  );
  const murabahaContractId = mrbResult.contractId;

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "MURABAHA_CONTRACT:ACCRUE_MARGIN",
    {
      contractId: murabahaContractId,
      accrueNextUnaccrued: true,
    },
    { idempotencyKey: `${keyPrefix}:mrb:accrue` }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "MURABAHA_CONTRACT:REPAY",
    {
      contractId: murabahaContractId,
      amountMinor: "20000", // $200.00
      paymentType: "VAULT",
      note: "Golden epoch partial Murabaha repayment",
    },
    {
      idempotencyKey: `${keyPrefix}:mrb:repay`,
      amountMinor: 20000n,
      assetCode: "USD",
    }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "MURABAHA_CONTRACT:APPLY_OVERDUE",
    {
      contractId: murabahaContractId,
      policyMode: "TAZIR_CHARITY",
      amountMinor: "2500", // $25.00 -> GL 2410 Charity Pool
      paymentType: "VAULT",
      solvencyVerified: true,
      collectImmediately: true,
    },
    {
      idempotencyKey: `${keyPrefix}:mrb:tazir`,
      amountMinor: 2500n,
      assetCode: "USD",
    }
  );

  // -------------------------------------------------------------------------
  // STEP 6: Salam Advance ($10,000 for 1,000.000 SKU-RICE-PREM)
  //         -> Partial (500.000) + Final (500.000) Delivery into 1420 -> Spot Sale (200.000 @ $2,300)
  // -------------------------------------------------------------------------
  const salamResult = await dispatchAndAutoApprove<{ contractId: string }>(
    ctxMaker,
    ctxChecker,
    "SALAM_CONTRACT:EXECUTE_ADVANCE",
    {
      salamRole: "BANK_AS_BUYER",
      sellerPartyId: "PARTY_AGRO",
      sku: "SKU-RICE-PREM",
      itemName: "Premium Jasmine Rice (kg)",
      commodityGradeSpec: "GRADE-A-5PCT-BROKEN",
      warehouseId: "WH-HO-01",
      totalAdvanceMinor: "1000000", // $10,000.00
      contractedQtyMinor: "1000000", // 1,000.000 SPEC_UNIT
      maturityDate: "2026-04-15",
      paymentType: "CASH",
      note: "Golden epoch Salam agricultural advance",
    },
    {
      idempotencyKey: `${keyPrefix}:salam:advance`,
      amountMinor: 1000000n,
      assetCode: "USD",
    }
  );
  const salamContractId = salamResult.contractId;

  const salamDel1 = await dispatchAndAutoApprove<{ lotId: string }>(
    ctxMaker,
    ctxChecker,
    "SALAM_CONTRACT:FULFILL_DELIVERY",
    {
      contractId: salamContractId,
      deliveredQtyMinor: "500000", // 500.000 SPEC_UNIT
      qualityInspectionRef: "QC-SLM-001",
      batchId: "SALAM-B01",
      note: "Partial delivery (50%)",
    },
    { idempotencyKey: `${keyPrefix}:salam:del-1` }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "SALAM_CONTRACT:FULFILL_DELIVERY",
    {
      contractId: salamContractId,
      deliveredQtyMinor: "500000", // 500.000 SPEC_UNIT
      qualityInspectionRef: "QC-SLM-002",
      batchId: "SALAM-B01",
      note: "Final delivery (50%)",
    },
    { idempotencyKey: `${keyPrefix}:salam:del-2` }
  );

  await dispatchAndAutoApprove(
    ctxMaker,
    ctxChecker,
    "SALAM_INVENTORY:SPOT_SALE",
    {
      lotId: salamDel1.lotId,
      buyerPartyId: "PARTY_BUDI",
      soldQtyMinor: "200000", // 200.000 SPEC_UNIT ($2,000 carrying cost)
      saleProceedsMinor: "230000", // $2,300.00 proceeds (+$300 gain)
      paymentType: "CASH",
      note: "Golden epoch Salam commodity spot sale",
    },
    {
      idempotencyKey: `${keyPrefix}:salam:spot-sale`,
      amountMinor: 230000n,
      assetCode: "USD",
    }
  );

  // -------------------------------------------------------------------------
  // STEP 7: Subscribe 3 DST-POOL-A positions ($10,000 each)
  //         -> Stage $1,000 Hamilton distribution intentionally left AWAITING_APPROVAL
  // -------------------------------------------------------------------------
  const poolPositionIds: string[] = [];
  for (const sub of [
    { posKey: "amina", partyId: "PARTY_AMINA", linkedDepositAccountId: aminaUsdId },
    { posKey: "budi", partyId: "PARTY_BUDI", linkedDepositAccountId: budiUsdId },
    { posKey: "citra", partyId: "PARTY_CITRA", linkedDepositAccountId: citraUsdId },
  ]) {
    const posRes = await dispatchAndAutoApprove<{ posId: string }>(
      ctxMaker,
      ctxChecker,
      "INVESTMENT_POOL:SUBSCRIBE",
      {
        partyId: sub.partyId,
        productCode: "DST-POOL-A",
        linkedDepositAccountId: sub.linkedDepositAccountId,
        paymentType: "CASH",
        amountMinor: "1000000", // $10,000.00 each
        lockInDays: 30,
        note: `Golden epoch DST Pool A subscription (${sub.posKey})`,
      },
      {
        idempotencyKey: `${keyPrefix}:pool:sub:${sub.posKey}`,
        amountMinor: 1000000n,
        assetCode: "USD",
      }
    );
    poolPositionIds.push(posRes.posId);
  }

  // Intentionally leave AWAITING_APPROVAL so Governance displays 1 live pending 4-eyes item!
  const pendingDist = await dispatchCommand(
    ctxMaker,
    "INVESTMENT_POOL:DECLARE_DISTRIBUTION",
    {
      productCode: "DST-POOL-A",
      periodStartDate: rotation.businessDate,
      periodEndDate: rotation.businessDate,
      grossPoolProfitMinor: "100000", // $1,000.00
      investorNisbahBps: 10000, // 100% -> $1,000.00 Hamilton distribution
      note: "Golden epoch staged profit distribution (awaiting 4-eyes approval)",
    },
    {
      idempotencyKey: `${keyPrefix}:pool:declare-pending`,
      amountMinor: 100000n,
      assetCode: "USD",
    }
  );

  // -------------------------------------------------------------------------
  // STEP 8: Verify live zero-variance invariants across ALL offices
  // -------------------------------------------------------------------------
  const invariants = await runInvariantsCheck(ctxMaker, "ALL");
  if (!invariants.ok) {
    throw new BankingError(
      "SEED_INVARIANT_FAILURE",
      500,
      `Golden epoch ${rotation.newEpochId} failed invariant verification (audit ${invariants.auditRowsPassed}/${invariants.totalAuditRows}, maxVariance=${invariants.maxVariance.toString(10)}, bsDelta=${invariants.balanceSheetDeltaUsd.toString(10)}, auditChainValid=${String(invariants.auditHashChainValid)}).`,
      {
        epochId: rotation.newEpochId,
        auditRowsPassed: invariants.auditRowsPassed,
        totalAuditRows: invariants.totalAuditRows,
        maxVariance: invariants.maxVariance.toString(10),
        balanceSheetDeltaUsd: invariants.balanceSheetDeltaUsd.toString(10),
        goldReserveCoverageOk: invariants.goldReserveCoverageOk,
        goldExactClosureDelta: invariants.goldExactClosureDelta.toString(10),
        salamSpecClosureDelta: invariants.salamSpecClosureDelta.toString(10),
        salamBridgeResidualUsd: invariants.salamBridgeResidualUsd.toString(10),
        auditHashChainValid: invariants.auditHashChainValid,
      }
    );
  }

  return {
    previousEpochId: rotation.previousEpochId,
    epochId: rotation.newEpochId,
    businessDate: rotation.businessDate,
    cobDate: rotation.cobDate,
    dateEpoch: rotation.dateEpoch,
    version: rotation.version,
    coaSeeded: coaResult.seededCount,
    productsSeeded: productResult.seededCount,
    officesSeeded:
      typeof officeResult === "object" &&
      officeResult !== null &&
      "seededCount" in officeResult
        ? Number((officeResult as { seededCount: number }).seededCount)
        : 2,
    partiesCreated: [
      "PARTY_AMINA",
      "PARTY_BUDI",
      "PARTY_CITRA",
      "PARTY_TELLER_1",
      "PARTY_AGRO",
    ],
    pendingApprovalCommandId: pendingDist.commandId,
    pendingApprovalCommandKey: "INVESTMENT_POOL:DECLARE_DISTRIBUTION",
    tellerSessionId: shiftId,
    poId,
    murabahaContractId,
    salamContractId,
    salamLotId: salamDel1.lotId,
    depositAccountIds: {
      aminaUsd: aminaUsdId,
      budiUsd: budiUsdId,
      citraUsd: citraUsdId,
      aminaGold: aminaGoldId,
    },
    poolPositionIds,
    invariants,
  };
}
