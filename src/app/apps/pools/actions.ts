"use server";

import { randomUUID } from "node:crypto";
import { revalidatePath } from "next/cache";
import { assertRole, getAllowedRolesForCommand } from "@/lib/auth";
import { getExecutionContext } from "@/lib/context";
import {
  serializeBankingError,
  type SerializedBankingError,
} from "@/lib/errors";
import { getFirebaseAdmin } from "@/lib/firebase-admin";
import { parseMinor, serializeBigInts } from "@/lib/money";
import { dispatchCommand } from "@/modules/governance/command-pipeline";
import { settleDistributionBatchOrchestrator } from "@/modules/pools/pool-service";
import type {
  DistributionRunDoc,
  PoolPaymentType,
  PoolPositionDoc,
  PoolProductCode,
} from "@/modules/pools/types";

type ActionResult<T> = { ok: true; data: T } | SerializedBankingError;

export async function subscribePoolAction(input: {
  posId?: string;
  partyId: string;
  productCode: PoolProductCode;
  linkedDepositAccountId: string;
  paymentType: PoolPaymentType;
  amountStr: string;
  lockInDays?: number;
  minimumActiveDays?: number;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    posId?: string;
    lotId?: string;
    journalEntryId?: string;
    position?: PoolPositionDoc;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("INVESTMENT_POOL:SUBSCRIBE"),
      "INVESTMENT_POOL:SUBSCRIBE"
    );
    const amountMinor = parseMinor(input.amountStr, "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `pool-sub-${input.productCode}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "INVESTMENT_POOL:SUBSCRIBE",
      {
        posId: input.posId?.trim() || undefined,
        partyId: input.partyId.trim(),
        productCode: input.productCode,
        linkedDepositAccountId: input.linkedDepositAccountId.trim(),
        paymentType: input.paymentType,
        amountMinor: amountMinor.toString(10),
        lockInDays: input.lockInDays,
        minimumActiveDays: input.minimumActiveDays,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          posId?: string;
          lotId?: string;
          journalEntryId?: string;
          position?: PoolPositionDoc;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        posId: res?.posId,
        lotId: res?.lotId,
        journalEntryId: res?.journalEntryId,
        position: res?.position,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function redeemPoolAction(input: {
  posId: string;
  amountStr: string;
  closeIfZero?: boolean;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    posId?: string;
    journalEntryId?: string;
    remainingPrincipalMinor?: string;
    position?: PoolPositionDoc;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("INVESTMENT_POOL:REDEEM"),
      "INVESTMENT_POOL:REDEEM"
    );
    const amountMinor = parseMinor(input.amountStr, "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `pool-red-${input.posId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "INVESTMENT_POOL:REDEEM",
      {
        posId: input.posId.trim(),
        amountMinor: amountMinor.toString(10),
        closeIfZero: Boolean(input.closeIfZero),
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          posId?: string;
          journalEntryId?: string;
          remainingPrincipalMinor?: string;
          position?: PoolPositionDoc;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        posId: res?.posId,
        journalEntryId: res?.journalEntryId,
        remainingPrincipalMinor: res?.remainingPrincipalMinor,
        position: res?.position,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function declareDistributionAction(input: {
  runId?: string;
  productCode: PoolProductCode;
  periodStartDate: string;
  periodEndDate: string;
  grossPoolProfitStr: string;
  investorNisbahBps: number;
  roundingStepMinor?: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    runId?: string;
    itemCount?: number;
    journalEntryId?: string;
    run?: DistributionRunDoc;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("INVESTMENT_POOL:DECLARE_DISTRIBUTION"),
      "INVESTMENT_POOL:DECLARE_DISTRIBUTION"
    );
    const grossMinor = parseMinor(input.grossPoolProfitStr, "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `pool-decl-${input.productCode}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "INVESTMENT_POOL:DECLARE_DISTRIBUTION",
      {
        runId: input.runId?.trim() || undefined,
        productCode: input.productCode,
        periodStartDate: input.periodStartDate.trim(),
        periodEndDate: input.periodEndDate.trim(),
        grossPoolProfitMinor: grossMinor.toString(10),
        investorNisbahBps: Number(input.investorNisbahBps),
        roundingStepMinor: input.roundingStepMinor?.trim() || undefined,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: grossMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          runId?: string;
          itemCount?: number;
          journalEntryId?: string;
          run?: DistributionRunDoc;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        runId: res?.runId,
        itemCount: res?.itemCount,
        journalEntryId: res?.journalEntryId,
        run: res?.run,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function settleDistributionBatchAction(input: {
  runId: string;
  maxItemsPerPass?: number;
  idempotencyKey?: string;
}): Promise<
  ActionResult<
    Awaited<ReturnType<typeof settleDistributionBatchOrchestrator>>
  >
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("INVESTMENT_POOL:SETTLE_BATCH"),
      "INVESTMENT_POOL:SETTLE_BATCH"
    );

    const { db } = getFirebaseAdmin();
    const result = await settleDistributionBatchOrchestrator(db, ctx, {
      runId: input.runId.trim(),
      maxItemsPerPass: input.maxItemsPerPass,
    });

    revalidatePath("/", "layout");

    return {
      ok: true,
      data: serializeBigInts(result),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}
