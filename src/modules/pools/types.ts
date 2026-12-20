import "server-only";

export type PoolProductCode = "DST-POOL-A" | "EQ-SHARES-01";
export type PoolType = "DST_MUDHARABAH" | "MEMBER_SHARES";
export type PoolPositionStatus = "ACTIVE" | "CLOSED";
export type DistributionRunStatus = "DECLARED" | "SETTLING" | "SETTLED";
export type DistributionItemStatus = "INITIATED" | "POSTED" | "FAILED";
export type PoolPaymentType = "CASH" | "DEPOSIT_AUTO";

export interface PoolSubscriptionLot {
  lotId: string;
  subscribedDate: string;
  originalPrincipalMinor: string;
  remainingPrincipalMinor: string;
  journalEntryId: string;
}

export interface PoolActivityRecord {
  activityId: string;
  type: "SUBSCRIBE" | "REDEEM" | "DISTRIBUTION_PAYOUT";
  amountMinor: string;
  businessDate: string;
  journalEntryId: string | null;
  referenceId: string | null;
  note: string;
  createdAtIso: string;
}

/**
 * Collection: tenants/{tenantId}/epochs/{epochId}/pool_positions/{posId}
 */
export interface PoolPositionDoc {
  posId: string;
  officeId: string;
  partyId: string;
  partyName: string;
  productCode: PoolProductCode;
  poolType: PoolType;
  assetCode: "USD";
  status: PoolPositionStatus;
  linkedDepositAccountId: string;
  principalMinor: string;
  lockInDays: number;
  minimumActiveDays: number;
  lots: PoolSubscriptionLot[];
  activities: PoolActivityRecord[];
  totalDistributedMinor: string;
  openedBusinessDate: string;
  closedBusinessDate: string | null;
  lastActivityBusinessDate: string;
  version: number;
  createdAtIso: string;
  updatedAtIso: string;
}

/**
 * Collection: tenants/{tenantId}/epochs/{epochId}/distribution_runs/{runId}
 */
export interface DistributionRunDoc {
  runId: string;
  officeId: string;
  productCode: PoolProductCode;
  poolType: PoolType;
  assetCode: "USD";
  periodStartDate: string;
  periodEndDate: string;
  grossPoolProfitMinor: string;
  investorNisbahBps: number;
  totalDeclaredMinor: string;
  roundingStepMinor: string;
  totalWeightUnitDays: string;
  itemCount: number;
  paidMinor: string;
  remainingMinor: string;
  postedCount: number;
  failedCount: number;
  status: DistributionRunStatus;
  declarationJournalEntryId: string;
  debitGlCode: string;
  clearingGlCode: string;
  declaredByActorId: string;
  declaredBusinessDate: string;
  settledBusinessDate: string | null;
  version: number;
  createdAtIso: string;
  updatedAtIso: string;
}

/**
 * Collection: tenants/{tenantId}/epochs/{epochId}/distribution_items/{runId}__{posId}
 */
export interface DistributionItemDoc {
  itemId: string;
  runId: string;
  officeId: string;
  posId: string;
  partyId: string;
  linkedDepositAccountId: string;
  productCode: PoolProductCode;
  assetCode: "USD";
  weightUnitDays: string;
  payoutMinor: string;
  status: DistributionItemStatus;
  settlementJournalEntryId: string | null;
  errorCode: string | null;
  errorMessage: string | null;
  attempts: number;
  settledBusinessDate: string | null;
  createdAtIso: string;
  updatedAtIso: string;
}

export interface HamiltonWeightInput {
  posId: string;
  weight: bigint;
}

export interface HamiltonAllocationResult {
  posId: string;
  weight: bigint;
  baseUnits: bigint;
  remainder: bigint;
  bonusUnit: bigint;
  allocatedUnits: bigint;
  payoutMinor: bigint;
}

export interface SubscribePoolInput {
  posId?: string;
  partyId: string;
  productCode: PoolProductCode;
  linkedDepositAccountId: string;
  paymentType: PoolPaymentType;
  amountMinor: string;
  lockInDays?: number;
  minimumActiveDays?: number;
  note?: string;
  idempotencyKey?: string;
}

export interface RedeemPoolInput {
  posId: string;
  amountMinor: string;
  closeIfZero?: boolean;
  note?: string;
  idempotencyKey?: string;
}

export interface DeclareDistributionInput {
  runId?: string;
  productCode: PoolProductCode;
  periodStartDate: string;
  periodEndDate: string;
  grossPoolProfitMinor: string;
  investorNisbahBps: number;
  roundingStepMinor?: string;
  note?: string;
  idempotencyKey?: string;
}

export interface SettleDistributionBatchInput {
  runId: string;
  maxItemsPerPass?: number;
}
