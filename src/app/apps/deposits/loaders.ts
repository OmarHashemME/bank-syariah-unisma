import "server-only";

import type { ExecutionContext } from "@/lib/context";
import { serializeBigInts } from "@/lib/money";
import {
  listAccountHolds,
  listDepositAccounts,
  listDepositTransactions,
} from "@/modules/deposits/deposit-service";
import {
  getDepositsTellerControlBalances,
  listTellerCashEvents,
  listTellerSessions,
} from "@/modules/deposits/teller-service";
import { listParties } from "@/modules/parties/party-service";

export async function loadDepositsWorkbenchState(ctx: ExecutionContext) {
  const [
    accounts,
    transactions,
    holds,
    tellerSessions,
    cashEvents,
    parties,
    controlBalances,
  ] = await Promise.all([
    listDepositAccounts(ctx),
    listDepositTransactions(ctx),
    listAccountHolds(ctx),
    listTellerSessions(ctx),
    listTellerCashEvents(ctx),
    listParties(ctx),
    getDepositsTellerControlBalances(ctx),
  ]);

  const activeParties = parties
    .filter((p) => p.kycStatus === "ACTIVE")
    .map((p) => ({
      partyId: p.partyId,
      legalName: p.legalName,
      partyType: p.partyType,
      officeId: p.officeId,
    }));

  return serializeBigInts({
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    officeId: ctx.officeId,
    actorId: ctx.actorId,
    role: ctx.role,
    businessDate: ctx.businessDate,
    dayStatus: ctx.dayStatus,
    accounts,
    transactions,
    holds,
    tellerSessions,
    cashEvents,
    activeParties,
    controlBalances,
  });
}
