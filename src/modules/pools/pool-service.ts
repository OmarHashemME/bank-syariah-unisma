import "server-only";
import type { Firestore, Transaction } from "firebase-admin/firestore";
import type { ExecutionContext } from "@/lib/context";
import { sha256Hex } from "@/lib/crypto";
import { BankingError } from "@/lib/errors";
import {
  epochColFromCtx,
  epochDocFromCtx,
  getFirebaseAdmin,
} from "@/lib/firebase-admin";
import {
  batchResolveProductGlsTx,
  loadProductGlMappingTx,
  resolveProductGl,
} from "@/modules/accounting/product-gl.service";
import {
  prepareCreditDepositTx,
  prepareDebitDepositTx,
} from "@/modules/deposits/deposit-service";
import type { DepositAccountDoc } from "@/modules/deposits/types";
import { prepareJournalEntryTx } from "@/modules/ledger/ledger-engine";
import { assertActivePartyTx } from "@/modules/parties/party-service";
import {
  allocateHamiltonBigInt,
  computeWeightedUnitDays,
  daysBetween,
} from "./hamilton";
import type {
  DeclareDistributionInput,
  DistributionItemDoc,
  DistributionRunDoc,
  DistributionRunStatus,
  PoolPositionDoc,
  PoolProductCode,
  PoolSubscriptionLot,
  PoolType,
  RedeemPoolInput,
  SettleDistributionBatchInput,
  SubscribePoolInput,
} from "./types";

const DEFAULT_LOCK_IN_DAYS = 30;
const DEFAULT_MAX_ITEMS_PER_PASS = 100;
const POOL_ID_REGEX = /^[A-Z0-9_-]{3,48}$/;

function resolveDb(dbOverride?: Firestore): Firestore {
  return dbOverride ?? getFirebaseAdmin().db;
}

function generateDeterministicId(prefix: string, seed: string): string {
  const hash = sha256Hex(seed).slice(0, 12).toUpperCase();
  return `${prefix}-${hash}`;
}

function parsePositiveBigInt(raw: string, fieldName: string): bigint {
  const trimmed = raw?.trim() ?? "";
  if (!/^\d+$/.test(trimmed)) {
    throw new BankingError(
      "INVALID_AMOUNT",
      422,
      `${fieldName} must be a non-negative integer string in minor units.`
    );
  }
  const value = BigInt(trimmed);
  if (value <= 0n) {
    throw new BankingError(
      "INVALID_AMOUNT",
      422,
      `${fieldName} must be strictly positive.`
    );
  }
  return value;
}

function productToPoolType(productCode: PoolProductCode): PoolType {
  if (productCode === "DST-POOL-A") return "DST_MUDHARABAH";
  if (productCode === "EQ-SHARES-01") return "MEMBER_SHARES";
  throw new BankingError(
    "INVALID_POOL_PRODUCT",
    422,
    `Unsupported pool productCode "${String(productCode)}". Expected DST-POOL-A or EQ-SHARES-01.`
  );
}

function compareUtf16(a: string, b: string): number {
  if (a < b) return -1;
  if (a > b) return 1;
  return 0;
}

/**
 * Subscribe (new position or top-up existing ACTIVE position) to DST-POOL-A or EQ-SHARES-01.
 * Strict 3-phase Firestore transaction pattern: all reads -> validation -> writes.
 */
export async function subscribePoolTx(
  tx: Transaction,
  ctx: ExecutionContext,
  input: SubscribePoolInput,
  dbOverride?: Firestore
): Promise<{
  position: PoolPositionDoc;
  posId: string;
  lotId: string;
  journalEntryId: string;
  commit: (writeTx: Transaction) => void;
}> {
  const db = resolveDb(dbOverride);
  const amountMinor = parsePositiveBigInt(input.amountMinor, "amountMinor");
  const poolType = productToPoolType(input.productCode);

  const partyId = input.partyId?.trim() ?? "";
  const depositId = input.linkedDepositAccountId?.trim() ?? "";
  if (!partyId) {
    throw new BankingError("PARTY_NOT_FOUND", 422, "partyId is required.");
  }
  if (!depositId) {
    throw new BankingError(
      "DEPOSIT_ACCOUNT_NOT_FOUND",
      422,
      "linkedDepositAccountId is required."
    );
  }

  const idemKey =
    input.idempotencyKey?.trim() ||
    ctx.idempotencyKey ||
    `${ctx.requestId}:pool-subscribe`;

  const posId = input.posId?.trim()
    ? input.posId.trim().toUpperCase()
    : generateDeterministicId(
        input.productCode === "DST-POOL-A" ? "DST" : "EQS",
        `${ctx.officeId}:${partyId}:${input.productCode}:${idemKey}`
      );

  if (!POOL_ID_REGEX.test(posId)) {
    throw new BankingError(
      "INVALID_POOL_POSITION_ID",
      422,
      `Invalid posId "${posId}". Must match /^[A-Z0-9_-]{3,48}$/.`
    );
  }

  const principalRole =
    input.productCode === "DST-POOL-A" ? "TEMP_SYIRKAH_POOL" : "EQUITY_PAID_IN";

  // === PHASE 1: ALL READS ===
  const posRef = epochDocFromCtx(db, ctx, "pool_positions", posId);
  const depositRef = epochDocFromCtx(db, ctx, "deposit_accounts", depositId);

  const [posSnap, party, depositSnap, productMap, resolved] = await Promise.all([
    tx.get(posRef),
    assertActivePartyTx(tx, ctx, partyId, undefined, db),
    tx.get(depositRef),
    loadProductGlMappingTx(tx, ctx, input.productCode, db),
    batchResolveProductGlsTx(
      tx,
      ctx,
      input.productCode,
      [
        {
          key: "fundSource",
          role: "FUND_SOURCE",
          options: {
            assetCode: "USD",
            ...(input.paymentType === "DEPOSIT_AUTO"
              ? { paymentType: "DEPOSIT_AUTO" }
              : {}),
          },
        },
        {
          key: "poolControl",
          role: principalRole,
          options: { assetCode: "USD" },
        },
      ],
      db
    ),
  ]);

  // === PHASE 2: VALIDATION ===
  if (productMap.status !== "ACTIVE") {
    throw new BankingError(
      "PRODUCT_NOT_POSTABLE",
      422,
      `Product ${input.productCode} is in status ${productMap.status}; must be ACTIVE.`
    );
  }
  if (party.officeId !== ctx.officeId) {
    throw new BankingError(
      "OFFICE_ISOLATION_VIOLATION",
      403,
      `Party ${party.partyId} belongs to office ${party.officeId}, not ${ctx.officeId}.`
    );
  }
  if (!depositSnap.exists) {
    throw new BankingError(
      "DEPOSIT_ACCOUNT_NOT_FOUND",
      404,
      `Linked deposit account ${depositId} not found.`
    );
  }
  const deposit = depositSnap.data() as DepositAccountDoc;
  if (deposit.officeId !== ctx.officeId) {
    throw new BankingError(
      "OFFICE_ISOLATION_VIOLATION",
      403,
      `Linked deposit account ${depositId} belongs to office ${deposit.officeId}, not ${ctx.officeId}.`
    );
  }
  if (deposit.status !== "ACTIVE") {
    throw new BankingError(
      "DEPOSIT_NOT_ACTIVE",
      422,
      `Linked deposit account ${depositId} must be ACTIVE (current: ${deposit.status}).`
    );
  }
  if (deposit.assetCode !== "USD") {
    throw new BankingError(
      "DEPOSIT_ASSET_MISMATCH",
      422,
      `Linked deposit account ${depositId} must be USD (current: ${deposit.assetCode}).`
    );
  }
  if (deposit.partyId !== party.partyId) {
    throw new BankingError(
      "DEPOSIT_OWNER_MISMATCH",
      422,
      `Linked deposit account ${depositId} is owned by ${deposit.partyId}, not ${party.partyId}.`
    );
  }

  let existingPos: PoolPositionDoc | null = null;
  if (posSnap.exists) {
    existingPos = posSnap.data() as PoolPositionDoc;
    if (existingPos.officeId !== ctx.officeId) {
      throw new BankingError(
        "OFFICE_ISOLATION_VIOLATION",
        403,
        `Position ${posId} belongs to office ${existingPos.officeId}, not ${ctx.officeId}.`
      );
    }
    if (existingPos.status === "CLOSED") {
      throw new BankingError(
        "POOL_POSITION_CLOSED",
        409,
        `Pool position ${posId} is CLOSED and cannot accept new subscriptions.`
      );
    }
    if (
      existingPos.productCode !== input.productCode ||
      existingPos.partyId !== party.partyId
    ) {
      throw new BankingError(
        "POOL_PRODUCT_MISMATCH",
        422,
        `Position ${posId} belongs to (${existingPos.productCode}, ${existingPos.partyId}), cannot top-up with (${input.productCode}, ${party.partyId}).`
      );
    }
  }

  const note = input.note?.trim() || `${input.productCode} subscription`;
  const preparedJe = await prepareJournalEntryTx(
    tx,
    ctx,
    {
      officeId: ctx.officeId,
      effectiveDate: ctx.businessDate,
      idempotencyKey: idemKey,
      description: `Pool subscribe ${posId} (${input.productCode}): ${note}`,
      sourceModule: "pools",
      sourceEntityId: posId,
      legs: [
        {
          glCode: resolved.fundSource.glCode,
          assetCode: "USD",
          side: "DEBIT",
          amountMinor,
          memo: `Subscribe ${posId} via ${input.paymentType}`,
        },
        {
          glCode: resolved.poolControl.glCode,
          assetCode: "USD",
          side: "CREDIT",
          amountMinor,
          memo: `${input.productCode} principal ${posId}`,
        },
      ],
    },
    db
  );

  let debitOp: Awaited<ReturnType<typeof prepareDebitDepositTx>> | null = null;
  if (input.paymentType === "DEPOSIT_AUTO") {
    debitOp = await prepareDebitDepositTx(
      tx,
      ctx,
      {
        accountId: deposit.accountId,
        amountMinor,
        expectedAssetCode: "USD",
        referenceId: posId,
        note: `Auto-debit pool subscription ${posId}`,
        journalEntryId: preparedJe.entryId,
      },
      db
    );
  }

  const nowIso = ctx.nowIso || new Date().toISOString();
  const lotId = generateDeterministicId("LOT", `${posId}:${idemKey}`);
  const newLot: PoolSubscriptionLot = {
    lotId,
    subscribedDate: ctx.businessDate,
    originalPrincipalMinor: amountMinor.toString(10),
    remainingPrincipalMinor: amountMinor.toString(10),
    journalEntryId: preparedJe.entryId,
  };

  const activityId = generateDeterministicId("ACT", `${posId}:SUB:${idemKey}`);
  const newActivity = {
    activityId,
    type: "SUBSCRIBE" as const,
    amountMinor: amountMinor.toString(10),
    businessDate: ctx.businessDate,
    journalEntryId: preparedJe.entryId,
    referenceId: lotId,
    note,
    createdAtIso: nowIso,
  };

  const nextPrincipal = existingPos
    ? BigInt(existingPos.principalMinor) + amountMinor
    : amountMinor;

  const lockInDays =
    input.lockInDays !== undefined
      ? Math.max(0, Math.trunc(input.lockInDays))
      : existingPos?.lockInDays ?? DEFAULT_LOCK_IN_DAYS;
  const minimumActiveDays =
    input.minimumActiveDays !== undefined
      ? Math.max(0, Math.trunc(input.minimumActiveDays))
      : existingPos?.minimumActiveDays ?? 0;

  const updatedPosition: PoolPositionDoc = existingPos
    ? {
        ...existingPos,
        linkedDepositAccountId: deposit.accountId,
        principalMinor: nextPrincipal.toString(10),
        lots: [...existingPos.lots, newLot],
        activities: [...existingPos.activities, newActivity],
        lastActivityBusinessDate: ctx.businessDate,
        version: existingPos.version + 1,
        updatedAtIso: nowIso,
      }
    : {
        posId,
        officeId: ctx.officeId,
        partyId: party.partyId,
        partyName: party.legalName,
        productCode: input.productCode,
        poolType,
        assetCode: "USD",
        status: "ACTIVE",
        linkedDepositAccountId: deposit.accountId,
        principalMinor: nextPrincipal.toString(10),
        lockInDays,
        minimumActiveDays,
        lots: [newLot],
        activities: [newActivity],
        totalDistributedMinor: "0",
        openedBusinessDate: ctx.businessDate,
        closedBusinessDate: null,
        lastActivityBusinessDate: ctx.businessDate,
        version: 1,
        createdAtIso: nowIso,
        updatedAtIso: nowIso,
      };

  // === PHASE 3: WRITES ONLY ===
  return {
    position: updatedPosition,
    posId,
    lotId,
    journalEntryId: preparedJe.entryId,
    commit(writeTx: Transaction) {
      preparedJe.commit(writeTx);
      if (debitOp) {
        debitOp.commit(writeTx);
      }
      writeTx.set(posRef, updatedPosition);
    },
  };
}

/**
 * Redeem unlocked principal FIFO from an ACTIVE pool position into the linked deposit account.
 * Enforces lock-in period guard per lot.
 */
export async function redeemPoolTx(
  tx: Transaction,
  ctx: ExecutionContext,
  input: RedeemPoolInput,
  dbOverride?: Firestore
): Promise<{
  position: PoolPositionDoc;
  posId: string;
  journalEntryId: string;
  remainingPrincipalMinor: string;
  commit: (writeTx: Transaction) => void;
}> {
  const db = resolveDb(dbOverride);
  const posId = input.posId?.trim() ?? "";
  if (!posId) {
    throw new BankingError("POOL_POSITION_NOT_FOUND", 404, "posId is required.");
  }
  const amountMinor = parsePositiveBigInt(input.amountMinor, "amountMinor");
  const idemKey =
    input.idempotencyKey?.trim() ||
    ctx.idempotencyKey ||
    `${ctx.requestId}:pool-redeem`;

  // === PHASE 1: READ POSITION ===
  const posRef = epochDocFromCtx(db, ctx, "pool_positions", posId);
  const posSnap = await tx.get(posRef);
  if (!posSnap.exists) {
    throw new BankingError(
      "POOL_POSITION_NOT_FOUND",
      404,
      `Pool position ${posId} not found.`
    );
  }
  const pos = posSnap.data() as PoolPositionDoc;
  if (pos.officeId !== ctx.officeId) {
    throw new BankingError(
      "OFFICE_ISOLATION_VIOLATION",
      403,
      `Position ${posId} belongs to office ${pos.officeId}, not ${ctx.officeId}.`
    );
  }
  if (pos.status !== "ACTIVE") {
    throw new BankingError(
      "POOL_POSITION_CLOSED",
      409,
      `Position ${posId} is ${pos.status} and cannot be redeemed.`
    );
  }

  const totalPrincipal = BigInt(pos.principalMinor);
  if (amountMinor > totalPrincipal) {
    throw new BankingError(
      "POOL_INSUFFICIENT_PRINCIPAL",
      422,
      `Redemption amount (${amountMinor.toString(10)}) exceeds principal (${totalPrincipal.toString(10)}).`
    );
  }

  const lockInDays = pos.lockInDays ?? DEFAULT_LOCK_IN_DAYS;
  let eligibleUnlockedMinor = 0n;
  for (const lot of pos.lots) {
    const rem = BigInt(lot.remainingPrincipalMinor);
    if (rem <= 0n) continue;
    const heldDays = daysBetween(lot.subscribedDate, ctx.businessDate);
    if (heldDays >= lockInDays) {
      eligibleUnlockedMinor += rem;
    }
  }

  if (amountMinor > eligibleUnlockedMinor) {
    throw new BankingError(
      "REDEMPTION_BLOCKED_BY_LOCKIN_PERIOD",
      422,
      `Requested redemption (${amountMinor.toString(10)}) exceeds unlocked eligible balance (${eligibleUnlockedMinor.toString(10)}). Lock-in period is ${lockInDays} day(s).`
    );
  }

  // FIFO deduction across unlocked lots only
  let remainingToRedeem = amountMinor;
  const nextLots: PoolSubscriptionLot[] = pos.lots.map((lot) => ({ ...lot }));
  for (const lot of nextLots) {
    if (remainingToRedeem === 0n) break;
    const rem = BigInt(lot.remainingPrincipalMinor);
    if (rem <= 0n) continue;
    const heldDays = daysBetween(lot.subscribedDate, ctx.businessDate);
    if (heldDays < lockInDays) continue;

    const take = rem < remainingToRedeem ? rem : remainingToRedeem;
    lot.remainingPrincipalMinor = (rem - take).toString(10);
    remainingToRedeem -= take;
  }

  const principalRole =
    pos.productCode === "DST-POOL-A" ? "TEMP_SYIRKAH_POOL" : "EQUITY_PAID_IN";

  const resolved = await batchResolveProductGlsTx(
    tx,
    ctx,
    pos.productCode,
    [
      {
        key: "poolControl",
        role: principalRole,
        options: { assetCode: "USD" },
      },
      {
        key: "depositAuto",
        role: "FUND_SOURCE",
        options: { assetCode: "USD", paymentType: "DEPOSIT_AUTO" },
      },
    ],
    db
  );

  const note = input.note?.trim() || `Redeem ${posId}`;
  const preparedJe = await prepareJournalEntryTx(
    tx,
    ctx,
    {
      officeId: pos.officeId,
      effectiveDate: ctx.businessDate,
      idempotencyKey: idemKey,
      description: `Pool redeem ${posId} (${pos.productCode}): ${note}`,
      sourceModule: "pools",
      sourceEntityId: posId,
      legs: [
        {
          glCode: resolved.poolControl.glCode,
          assetCode: "USD",
          side: "DEBIT",
          amountMinor,
          memo: `Redeem ${posId} principal`,
        },
        {
          glCode: resolved.depositAuto.glCode,
          assetCode: "USD",
          side: "CREDIT",
          amountMinor,
          memo: `Credit linked deposit ${pos.linkedDepositAccountId}`,
        },
      ],
    },
    db
  );

  const creditOp = await prepareCreditDepositTx(
    tx,
    ctx,
    {
      accountId: pos.linkedDepositAccountId,
      amountMinor,
      expectedAssetCode: "USD",
      referenceId: posId,
      note: `Pool redemption proceeds from ${posId}`,
      journalEntryId: preparedJe.entryId,
    },
    db
  );

  const newPrincipal = totalPrincipal - amountMinor;
  const shouldClose = newPrincipal === 0n && Boolean(input.closeIfZero);
  const nowIso = ctx.nowIso || new Date().toISOString();
  const activityId = generateDeterministicId("ACT", `${posId}:RED:${idemKey}`);

  const updatedPosition: PoolPositionDoc = {
    ...pos,
    status: shouldClose ? "CLOSED" : "ACTIVE",
    principalMinor: newPrincipal.toString(10),
    lots: nextLots,
    activities: [
      ...pos.activities,
      {
        activityId,
        type: "REDEEM",
        amountMinor: amountMinor.toString(10),
        businessDate: ctx.businessDate,
        journalEntryId: preparedJe.entryId,
        referenceId: pos.linkedDepositAccountId,
        note,
        createdAtIso: nowIso,
      },
    ],
    closedBusinessDate: shouldClose ? ctx.businessDate : pos.closedBusinessDate,
    lastActivityBusinessDate: ctx.businessDate,
    version: pos.version + 1,
    updatedAtIso: nowIso,
  };

  // === PHASE 3: WRITES ONLY ===
  return {
    position: updatedPosition,
    posId,
    journalEntryId: preparedJe.entryId,
    remainingPrincipalMinor: newPrincipal.toString(10),
    commit(writeTx: Transaction) {
      preparedJe.commit(writeTx);
      creditOp.commit(writeTx);
      writeTx.set(posRef, updatedPosition);
    },
  };
}

/**
 * Declare a profit or dividend distribution run using exact BigInt Hamilton allocation.
 * Debits PROFIT_DIST_EXPENSE (5220) or EQUITY_DIVIDEND_DEBIT (3230), credits DIST_CLEARING (2230).
 */
export async function declareDistributionTx(
  tx: Transaction,
  ctx: ExecutionContext,
  input: DeclareDistributionInput,
  dbOverride?: Firestore
): Promise<{
  run: DistributionRunDoc;
  runId: string;
  items: DistributionItemDoc[];
  journalEntryId: string;
  commit: (writeTx: Transaction) => void;
}> {
  const db = resolveDb(dbOverride);
  const poolType = productToPoolType(input.productCode);
  const grossPoolProfitMinor = parsePositiveBigInt(
    input.grossPoolProfitMinor,
    "grossPoolProfitMinor"
  );
  const stepMinor =
    input.roundingStepMinor && input.roundingStepMinor.trim().length > 0
      ? parsePositiveBigInt(input.roundingStepMinor, "roundingStepMinor")
      : 1n;

  if (
    input.periodStartDate > input.periodEndDate ||
    input.periodEndDate > ctx.businessDate
  ) {
    throw new BankingError(
      "INVALID_DISTRIBUTION_PERIOD",
      422,
      `Invalid period [${input.periodStartDate}..${input.periodEndDate}] for businessDate ${ctx.businessDate}.`
    );
  }

  const nisbahBps = Math.trunc(input.investorNisbahBps);
  if (input.productCode === "EQ-SHARES-01" && nisbahBps !== 10000) {
    throw new BankingError(
      "EQUITY_NISBAH_MUST_BE_10000",
      422,
      `EQ-SHARES-01 member dividend distribution requires investorNisbahBps === 10000 (got ${nisbahBps}).`
    );
  }
  if (nisbahBps < 1 || nisbahBps > 10000) {
    throw new BankingError(
      "INVALID_NISBAH_BPS",
      422,
      `investorNisbahBps must be within [1, 10000], got ${nisbahBps}.`
    );
  }

  const totalDeclaredMinor =
    (grossPoolProfitMinor * BigInt(nisbahBps)) / 10000n;
  if (totalDeclaredMinor <= 0n) {
    throw new BankingError(
      "INVALID_AMOUNT",
      422,
      "Declared distribution amount after nisbah ratio must be > 0."
    );
  }

  const idemKey =
    input.idempotencyKey?.trim() ||
    ctx.idempotencyKey ||
    `${ctx.requestId}:pool-declare`;

  const runId = input.runId?.trim()
    ? input.runId.trim().toUpperCase()
    : generateDeterministicId(
        "DIST",
        `${ctx.officeId}:${input.productCode}:${input.periodStartDate}:${input.periodEndDate}:${idemKey}`
      );

  const debitRole =
    input.productCode === "DST-POOL-A"
      ? "PROFIT_DIST_EXPENSE"
      : "EQUITY_DIVIDEND_DEBIT";

  // === PHASE 1: ALL READS (single-field query, zero composite indexes) ===
  const runRef = epochDocFromCtx(db, ctx, "distribution_runs", runId);
  const [existingRunSnap, officePositionsSnap, resolved] = await Promise.all([
    tx.get(runRef),
    tx.get(
      epochColFromCtx(db, ctx, "pool_positions").where(
        "officeId",
        "==",
        ctx.officeId
      )
    ),
    batchResolveProductGlsTx(
      tx,
      ctx,
      input.productCode,
      [
        { key: "debit", role: debitRole, options: { assetCode: "USD" } },
        {
          key: "clearing",
          role: "DIST_CLEARING",
          options: { assetCode: "USD" },
        },
      ],
      db
    ),
  ]);

  if (existingRunSnap.exists) {
    throw new BankingError(
      "DIST_RUN_DUPLICATE",
      409,
      `Distribution run ${runId} already exists.`
    );
  }

  const eligiblePositions = officePositionsSnap.docs
    .map((d) => d.data() as PoolPositionDoc)
    .filter(
      (p) => p.productCode === input.productCode && p.status === "ACTIVE"
    )
    .sort((a, b) => compareUtf16(a.posId, b.posId));

  if (eligiblePositions.length === 0) {
    throw new BankingError(
      "DIST_NO_ELIGIBLE_POSITIONS",
      422,
      `No ACTIVE ${input.productCode} positions found in office ${ctx.officeId}.`
    );
  }

  const weightInputs = eligiblePositions
    .map((pos) => ({
      pos,
      weight: computeWeightedUnitDays(
        pos,
        input.periodStartDate,
        input.periodEndDate
      ),
    }))
    .filter((entry) => entry.weight > 0n);

  if (weightInputs.length === 0) {
    throw new BankingError(
      "DIST_NO_ELIGIBLE_POSITIONS",
      422,
      `No ACTIVE ${input.productCode} positions accrued positive weighted unit-days in [${input.periodStartDate}..${input.periodEndDate}].`
    );
  }

  const allocations = allocateHamiltonBigInt(
    totalDeclaredMinor,
    weightInputs.map((w) => ({ posId: w.pos.posId, weight: w.weight })),
    stepMinor
  );

  const totalWeightUnitDays = allocations.reduce(
    (acc, row) => acc + row.weight,
    0n
  );

  const note =
    input.note?.trim() ||
    `${input.productCode} distribution [${input.periodStartDate}..${input.periodEndDate}]`;

  const preparedJe = await prepareJournalEntryTx(
    tx,
    ctx,
    {
      officeId: ctx.officeId,
      effectiveDate: ctx.businessDate,
      idempotencyKey: idemKey,
      description: `Declare distribution ${runId}: ${note}`,
      sourceModule: "pools",
      sourceEntityId: runId,
      legs: [
        {
          glCode: resolved.debit.glCode,
          assetCode: "USD",
          side: "DEBIT",
          amountMinor: totalDeclaredMinor,
          memo: `Distribution declaration ${runId}`,
        },
        {
          glCode: resolved.clearing.glCode,
          assetCode: "USD",
          side: "CREDIT",
          amountMinor: totalDeclaredMinor,
          memo: `Clearing payable ${runId}`,
        },
      ],
    },
    db
  );

  const nowIso = ctx.nowIso || new Date().toISOString();
  const posById = new Map(weightInputs.map((w) => [w.pos.posId, w.pos]));

  const items: DistributionItemDoc[] = allocations.map((alloc) => {
    const pos = posById.get(alloc.posId)!;
    return {
      itemId: `${runId}__${alloc.posId}`,
      runId,
      officeId: ctx.officeId,
      posId: alloc.posId,
      partyId: pos.partyId,
      linkedDepositAccountId: pos.linkedDepositAccountId,
      productCode: input.productCode,
      assetCode: "USD",
      weightUnitDays: alloc.weight.toString(10),
      payoutMinor: alloc.payoutMinor.toString(10),
      status: "INITIATED",
      settlementJournalEntryId: null,
      errorCode: null,
      errorMessage: null,
      attempts: 0,
      settledBusinessDate: null,
      createdAtIso: nowIso,
      updatedAtIso: nowIso,
    };
  });

  const runDoc: DistributionRunDoc = {
    runId,
    officeId: ctx.officeId,
    productCode: input.productCode,
    poolType,
    assetCode: "USD",
    periodStartDate: input.periodStartDate,
    periodEndDate: input.periodEndDate,
    grossPoolProfitMinor: grossPoolProfitMinor.toString(10),
    investorNisbahBps: nisbahBps,
    totalDeclaredMinor: totalDeclaredMinor.toString(10),
    roundingStepMinor: stepMinor.toString(10),
    totalWeightUnitDays: totalWeightUnitDays.toString(10),
    itemCount: items.length,
    paidMinor: "0",
    remainingMinor: totalDeclaredMinor.toString(10),
    postedCount: 0,
    failedCount: 0,
    status: "DECLARED",
    declarationJournalEntryId: preparedJe.entryId,
    debitGlCode: resolved.debit.glCode,
    clearingGlCode: resolved.clearing.glCode,
    declaredByActorId: ctx.actorId,
    declaredBusinessDate: ctx.businessDate,
    settledBusinessDate: null,
    version: 1,
    createdAtIso: nowIso,
    updatedAtIso: nowIso,
  };

  // === PHASE 3: WRITES ONLY ===
  return {
    run: runDoc,
    runId,
    items,
    journalEntryId: preparedJe.entryId,
    commit(writeTx: Transaction) {
      preparedJe.commit(writeTx);
      writeTx.set(runRef, runDoc);
      for (const item of items) {
        const itemRef = epochDocFromCtx(
          db,
          ctx,
          "distribution_items",
          item.itemId
        );
        writeTx.set(itemRef, item);
      }
    },
  };
}

/**
 * Direct multi-transaction orchestrator for settling declared distribution items.
 * Isolates per-item errors so one failed payout never rolls back sibling payouts.
 * Skips 0n journal entry emission for zero-payout items.
 */
export async function settleDistributionBatchOrchestrator(
  db: Firestore,
  ctx: ExecutionContext,
  input: SettleDistributionBatchInput
): Promise<{
  runId: string;
  finalStatus: DistributionRunStatus;
  processedInPass: number;
  postedInPass: number;
  failedInPass: number;
  skippedAlreadyPosted: number;
  paidMinor: string;
  remainingMinor: string;
  postedCount: number;
  failedCount: number;
}> {
  const runId = input.runId?.trim() ?? "";
  if (!runId) {
    throw new BankingError("DIST_RUN_NOT_FOUND", 404, "runId is required.");
  }

  const maxItems = Math.max(
    1,
    Math.trunc(input.maxItemsPerPass ?? DEFAULT_MAX_ITEMS_PER_PASS)
  );

  const runRef = epochDocFromCtx(db, ctx, "distribution_runs", runId);
  const initialRunSnap = await runRef.get();
  if (!initialRunSnap.exists) {
    throw new BankingError(
      "DIST_RUN_NOT_FOUND",
      404,
      `Distribution run ${runId} not found.`
    );
  }
  const initialRun = initialRunSnap.data() as DistributionRunDoc;
  if (initialRun.officeId !== ctx.officeId) {
    throw new BankingError(
      "OFFICE_ISOLATION_VIOLATION",
      403,
      `Distribution run ${runId} belongs to office ${initialRun.officeId}, not ${ctx.officeId}.`
    );
  }
  if (initialRun.status === "SETTLED") {
    throw new BankingError(
      "DIST_RUN_ALREADY_SETTLED",
      409,
      `Distribution run ${runId} is already SETTLED.`
    );
  }

  // Single-field query only (zero composite indexes)
  const itemsSnap = await epochColFromCtx(db, ctx, "distribution_items")
    .where("runId", "==", runId)
    .get();

  const pendingItems = itemsSnap.docs
    .map((d) => d.data() as DistributionItemDoc)
    .filter((i) => i.status === "INITIATED" || i.status === "FAILED")
    .sort((a, b) => compareUtf16(a.posId, b.posId))
    .slice(0, maxItems);

  let postedInPass = 0;
  let failedInPass = 0;
  let skippedAlreadyPosted = 0;

  for (const candidate of pendingItems) {
    const itemRef = epochDocFromCtx(
      db,
      ctx,
      "distribution_items",
      candidate.itemId
    );
    try {
      const outcome = await db.runTransaction(async (tx) => {
        const [runSnap, itemSnap, posSnap] = await Promise.all([
          tx.get(runRef),
          tx.get(itemRef),
          tx.get(epochDocFromCtx(db, ctx, "pool_positions", candidate.posId)),
        ]);

        if (!runSnap.exists || !itemSnap.exists) {
          throw new BankingError(
            "DIST_ITEM_NOT_FOUND",
            404,
            `Distribution item ${candidate.itemId} or run ${runId} missing.`
          );
        }

        const run = runSnap.data() as DistributionRunDoc;
        const item = itemSnap.data() as DistributionItemDoc;
        if (item.status === "POSTED") {
          return "SKIPPED" as const;
        }

        const nowIso = ctx.nowIso || new Date().toISOString();
        const payoutMinor = BigInt(item.payoutMinor);
        const wasFailed = item.status === "FAILED";
        const nextFailedCount = wasFailed
          ? Math.max(0, run.failedCount - 1)
          : run.failedCount;
        const nextPostedCount = run.postedCount + 1;
        const nextPaidMinor = BigInt(run.paidMinor) + payoutMinor;
        const nextRemainingMinor =
          BigInt(run.totalDeclaredMinor) - nextPaidMinor;

        if (payoutMinor === 0n) {
          // Do NOT emit a 0n journal entry for zero-payout items
          tx.update(itemRef, {
            status: "POSTED",
            settlementJournalEntryId: null,
            errorCode: null,
            errorMessage: null,
            attempts: item.attempts + 1,
            settledBusinessDate: ctx.businessDate,
            updatedAtIso: nowIso,
          });
          tx.update(runRef, {
            status: "SETTLING",
            paidMinor: nextPaidMinor.toString(10),
            remainingMinor: nextRemainingMinor.toString(10),
            postedCount: nextPostedCount,
            failedCount: nextFailedCount,
            version: run.version + 1,
            updatedAtIso: nowIso,
          });
          return "POSTED" as const;
        }

        const resolved = await batchResolveProductGlsTx(
          tx,
          ctx,
          run.productCode,
          [
            {
              key: "clearing",
              role: "DIST_CLEARING",
              options: { assetCode: "USD" },
            },
            {
              key: "depositAuto",
              role: "FUND_SOURCE",
              options: { assetCode: "USD", paymentType: "DEPOSIT_AUTO" },
            },
          ],
          db
        );

        const preparedJe = await prepareJournalEntryTx(
          tx,
          ctx,
          {
            officeId: run.officeId,
            effectiveDate: ctx.businessDate,
            idempotencyKey: `dist:${run.runId}:${item.posId}`,
            description: `Distribution payout ${run.runId} -> ${item.posId}`,
            sourceModule: "pools",
            sourceEntityId: item.itemId,
            legs: [
              {
                glCode: resolved.clearing.glCode,
                assetCode: "USD",
                side: "DEBIT",
                amountMinor: payoutMinor,
                memo: `Settle clearing ${run.runId}`,
              },
              {
                glCode: resolved.depositAuto.glCode,
                assetCode: "USD",
                side: "CREDIT",
                amountMinor: payoutMinor,
                memo: `Credit deposit ${item.linkedDepositAccountId}`,
              },
            ],
          },
          db
        );

        const creditOp = await prepareCreditDepositTx(
          tx,
          ctx,
          {
            accountId: item.linkedDepositAccountId,
            amountMinor: payoutMinor,
            expectedAssetCode: "USD",
            referenceId: item.itemId,
            note: `Distribution payout ${run.runId} (${item.posId})`,
            journalEntryId: preparedJe.entryId,
          },
          db
        );

        // Phase 3 writes
        preparedJe.commit(tx);
        creditOp.commit(tx);

        tx.update(itemRef, {
          status: "POSTED",
          settlementJournalEntryId: preparedJe.entryId,
          errorCode: null,
          errorMessage: null,
          attempts: item.attempts + 1,
          settledBusinessDate: ctx.businessDate,
          updatedAtIso: nowIso,
        });

        tx.update(runRef, {
          status: "SETTLING",
          paidMinor: nextPaidMinor.toString(10),
          remainingMinor: nextRemainingMinor.toString(10),
          postedCount: nextPostedCount,
          failedCount: nextFailedCount,
          version: run.version + 1,
          updatedAtIso: nowIso,
        });

        if (posSnap.exists) {
          const pos = posSnap.data() as PoolPositionDoc;
          const nextTotalDist = BigInt(pos.totalDistributedMinor) + payoutMinor;
          tx.update(epochDocFromCtx(db, ctx, "pool_positions", pos.posId), {
            totalDistributedMinor: nextTotalDist.toString(10),
            activities: [
              ...pos.activities,
              {
                activityId: generateDeterministicId(
                  "ACT",
                  `${pos.posId}:DIST:${run.runId}`
                ),
                type: "DISTRIBUTION_PAYOUT",
                amountMinor: payoutMinor.toString(10),
                businessDate: ctx.businessDate,
                journalEntryId: preparedJe.entryId,
                referenceId: run.runId,
                note: `Distribution payout from ${run.runId}`,
                createdAtIso: nowIso,
              },
            ],
            lastActivityBusinessDate: ctx.businessDate,
            version: pos.version + 1,
            updatedAtIso: nowIso,
          });
        }

        return "POSTED" as const;
      });

      if (outcome === "POSTED") {
        postedInPass += 1;
      } else {
        skippedAlreadyPosted += 1;
      }
    } catch (err: unknown) {
      failedInPass += 1;
      const errCode =
        err instanceof BankingError ? err.code : "DIST_ITEM_SETTLE_ERROR";
      const errMsg =
        err instanceof Error ? err.message : "Unknown settlement failure.";

      await db.runTransaction(async (failTx) => {
        const [runSnap, itemSnap] = await Promise.all([
          failTx.get(runRef),
          failTx.get(itemRef),
        ]);
        if (!runSnap.exists || !itemSnap.exists) return;

        const run = runSnap.data() as DistributionRunDoc;
        const item = itemSnap.data() as DistributionItemDoc;
        if (item.status === "POSTED") return;

        const wasFailed = item.status === "FAILED";
        const nowIso = ctx.nowIso || new Date().toISOString();

        failTx.update(itemRef, {
          status: "FAILED",
          errorCode: errCode,
          errorMessage: errMsg,
          attempts: item.attempts + 1,
          updatedAtIso: nowIso,
        });

        failTx.update(runRef, {
          status: "SETTLING",
          failedCount: wasFailed ? run.failedCount : run.failedCount + 1,
          version: run.version + 1,
          updatedAtIso: nowIso,
        });
      });
    }
  }

  // Final closure transaction
  const finalRun = await db.runTransaction(async (tx) => {
    const snap = await tx.get(runRef);
    const run = snap.data() as DistributionRunDoc;
    const rem = BigInt(run.remainingMinor);
    if (
      rem === 0n &&
      run.postedCount === run.itemCount &&
      run.failedCount === 0 &&
      run.status !== "SETTLED"
    ) {
      const nowIso = ctx.nowIso || new Date().toISOString();
      tx.update(runRef, {
        status: "SETTLED",
        settledBusinessDate: ctx.businessDate,
        version: run.version + 1,
        updatedAtIso: nowIso,
      });
      return {
        ...run,
        status: "SETTLED" as DistributionRunStatus,
        settledBusinessDate: ctx.businessDate,
      };
    }
    return run;
  });

  return {
    runId: finalRun.runId,
    finalStatus: finalRun.status,
    processedInPass: pendingItems.length,
    postedInPass,
    failedInPass,
    skippedAlreadyPosted,
    paidMinor: finalRun.paidMinor,
    remainingMinor: finalRun.remainingMinor,
    postedCount: finalRun.postedCount,
    failedCount: finalRun.failedCount,
  };
}

// === Query Helpers (Zero Composite Indexes) ===

export async function listPoolPositions(
  ctx: ExecutionContext,
  officeId?: string,
  dbOverride?: Firestore
): Promise<PoolPositionDoc[]> {
  const db = resolveDb(dbOverride);
  const targetOffice = officeId?.trim() || ctx.officeId;
  const snap = await epochColFromCtx(db, ctx, "pool_positions")
    .where("officeId", "==", targetOffice)
    .get();
  return snap.docs
    .map((d) => d.data() as PoolPositionDoc)
    .sort((a, b) => compareUtf16(a.posId, b.posId));
}

export async function listDistributionRuns(
  ctx: ExecutionContext,
  officeId?: string,
  dbOverride?: Firestore
): Promise<DistributionRunDoc[]> {
  const db = resolveDb(dbOverride);
  const targetOffice = officeId?.trim() || ctx.officeId;
  const snap = await epochColFromCtx(db, ctx, "distribution_runs")
    .where("officeId", "==", targetOffice)
    .get();
  return snap.docs
    .map((d) => d.data() as DistributionRunDoc)
    .sort((a, b) => b.createdAtIso.localeCompare(a.createdAtIso));
}

export async function listDistributionItems(
  ctx: ExecutionContext,
  officeId?: string,
  dbOverride?: Firestore
): Promise<DistributionItemDoc[]> {
  const db = resolveDb(dbOverride);
  const targetOffice = officeId?.trim() || ctx.officeId;
  const snap = await epochColFromCtx(db, ctx, "distribution_items")
    .where("officeId", "==", targetOffice)
    .get();
  return snap.docs
    .map((d) => d.data() as DistributionItemDoc)
    .sort((a, b) => compareUtf16(a.itemId, b.itemId));
}

/**
 * Helper verifying canonical GL resolution for both pool products without hardcoded codes.
 */
export async function getPoolProductGlSummary(
  ctx: ExecutionContext,
  dbOverride?: Firestore
): Promise<{
  dstPoolGlCode: string;
  dstExpenseGlCode: string;
  dstClearingGlCode: string;
  eqPaidInGlCode: string;
  eqDividendGlCode: string;
  eqClearingGlCode: string;
}> {
  const db = resolveDb(dbOverride);
  const [
    dstPool,
    dstExpense,
    dstClearing,
    eqPaidIn,
    eqDividend,
    eqClearing,
  ] = await Promise.all([
    resolveProductGl(null, ctx, "DST-POOL-A", "TEMP_SYIRKAH_POOL", { assetCode: "USD" }, db),
    resolveProductGl(null, ctx, "DST-POOL-A", "PROFIT_DIST_EXPENSE", { assetCode: "USD" }, db),
    resolveProductGl(null, ctx, "DST-POOL-A", "DIST_CLEARING", { assetCode: "USD" }, db),
    resolveProductGl(null, ctx, "EQ-SHARES-01", "EQUITY_PAID_IN", { assetCode: "USD" }, db),
    resolveProductGl(null, ctx, "EQ-SHARES-01", "EQUITY_DIVIDEND_DEBIT", { assetCode: "USD" }, db),
    resolveProductGl(null, ctx, "EQ-SHARES-01", "DIST_CLEARING", { assetCode: "USD" }, db),
  ]);
  return {
    dstPoolGlCode: dstPool.glCode,
    dstExpenseGlCode: dstExpense.glCode,
    dstClearingGlCode: dstClearing.glCode,
    eqPaidInGlCode: eqPaidIn.glCode,
    eqDividendGlCode: eqDividend.glCode,
    eqClearingGlCode: eqClearing.glCode,
  };
}
