import "server-only";

import type { ExecutionContext } from "@/lib/context";
import { serializeBigInts } from "@/lib/money";
import { listDepositAccounts } from "@/modules/deposits/deposit-service";
import { listParties } from "@/modules/parties/party-service";
import {
  getPoolProductGlSummary,
  listDistributionItems,
  listDistributionRuns,
  listPoolPositions,
} from "@/modules/pools/pool-service";

export async function loadPoolsWorkbenchState(ctx: ExecutionContext) {
  const [positions, runs, items, parties, deposits, glSummary] =
    await Promise.all([
      listPoolPositions(ctx),
      listDistributionRuns(ctx),
      listDistributionItems(ctx),
      listParties(ctx),
      listDepositAccounts(ctx),
      getPoolProductGlSummary(ctx).catch(() => ({
        dstPoolGlCode: "3110",
        dstExpenseGlCode: "5220",
        dstClearingGlCode: "2230",
        eqPaidInGlCode: "3210",
        eqDividendGlCode: "3230",
        eqClearingGlCode: "2230",
      })),
    ]);

  const activeParties = parties
    .filter((p) => p.officeId === ctx.officeId && p.kycStatus === "ACTIVE")
    .map((p) => ({
      partyId: p.partyId,
      legalName: p.legalName,
      partyType: p.partyType,
    }));

  const activeUsdDeposits = deposits
    .filter(
      (d) =>
        d.officeId === ctx.officeId &&
        d.assetCode === "USD" &&
        d.status === "ACTIVE"
    )
    .map((d) => ({
      accountId: d.accountId,
      accountNumber: d.accountNumber,
      partyId: d.partyId,
      availableBalanceMinor: d.availableBalanceMinor,
    }));

  return serializeBigInts({
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    officeId: ctx.officeId,
    actorId: ctx.actorId,
    role: ctx.role,
    businessDate: ctx.businessDate,
    dayStatus: ctx.dayStatus,
    positions,
    runs,
    items,
    activeParties,
    activeUsdDeposits,
    glSummary,
  });
}
