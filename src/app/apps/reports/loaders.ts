import "server-only";

import type { ExecutionContext } from "@/lib/context";
import { serializeBigInts } from "@/lib/money";
import {
  buildIncomeStatementReport,
  buildShariaBalanceSheetReport,
  buildTrialBalanceReport,
  computeParAgingReport,
  validateReportRequest,
} from "@/modules/reporting/statements-service";
import { runReconciliationAudit } from "@/modules/reporting/reconciliation-service";

export async function loadReportsWorkbenchState(
  ctx: ExecutionContext,
  requestedScope?: string
) {
  const officeScope = (requestedScope ?? ctx.officeId).trim() || ctx.officeId;
  validateReportRequest({ officeScope });

  const [
    trialBalance,
    balanceSheet,
    incomeStatement,
    parAging,
    reconciliation,
  ] = await Promise.all([
    buildTrialBalanceReport(ctx, officeScope),
    buildShariaBalanceSheetReport(ctx, officeScope),
    buildIncomeStatementReport(ctx, officeScope),
    computeParAgingReport(ctx, officeScope),
    runReconciliationAudit(ctx, officeScope),
  ]);

  return serializeBigInts({
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    officeId: ctx.officeId,
    officeScope,
    actorId: ctx.actorId,
    role: ctx.role,
    businessDate: ctx.businessDate,
    dayStatus: ctx.dayStatus,
    trialBalance,
    balanceSheet,
    incomeStatement,
    parAging,
    reconciliation,
  });
}

export type SerializedReportsWorkbenchState = Awaited<
  ReturnType<typeof loadReportsWorkbenchState>
>;
