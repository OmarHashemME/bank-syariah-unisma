import "server-only";
import { BankingError } from "@/lib/errors";
import type {
  HamiltonAllocationResult,
  HamiltonWeightInput,
  PoolPositionDoc,
} from "./types";

const MS_PER_UTC_DAY = 86_400_000;

function compareUtf16(a: string, b: string): number {
  if (a < b) return -1;
  if (a > b) return 1;
  return 0;
}

function parseUtcMidnightMs(isoDate: string): number {
  const datePart = isoDate.trim().slice(0, 10);
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(datePart);
  if (!match) {
    throw new BankingError(
      "INVALID_DATE_FORMAT",
      422,
      `Invalid ISO date "${isoDate}". Expected YYYY-MM-DD.`
    );
  }
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  return Date.UTC(year, month - 1, day);
}

/**
 * Exact UTC calendar day difference (endIso - startIso).
 */
export function daysBetween(startIso: string, endIso: string): number {
  const startMs = parseUtcMidnightMs(startIso);
  const endMs = parseUtcMidnightMs(endIso);
  return Math.trunc((endMs - startMs) / MS_PER_UTC_DAY);
}

/**
 * Pure BigInt Hamilton (Largest Remainder) Allocator.
 * Zero floating-point arithmetic.
 * Guarantees sum(payoutMinor) === totalProfitMinor.
 */
export function allocateHamiltonBigInt(
  totalProfitMinor: bigint,
  inputs: readonly HamiltonWeightInput[],
  stepMinor: bigint = 1n
): HamiltonAllocationResult[] {
  if (totalProfitMinor < 0n) {
    throw new BankingError(
      "HAMILTON_NEGATIVE_PROFIT",
      422,
      `totalProfitMinor must be >= 0n, received ${totalProfitMinor.toString(10)}.`
    );
  }
  if (stepMinor <= 0n) {
    throw new BankingError(
      "HAMILTON_INVALID_STEP",
      422,
      `stepMinor must be > 0n, received ${stepMinor.toString(10)}.`
    );
  }
  if (totalProfitMinor % stepMinor !== 0n) {
    throw new BankingError(
      "DIST_NOT_IN_MULTIPLES_OF",
      422,
      `totalProfitMinor (${totalProfitMinor.toString(10)}) must be an exact multiple of stepMinor (${stepMinor.toString(10)}).`
    );
  }
  if (inputs.length === 0) {
    throw new BankingError(
      "DIST_NO_ELIGIBLE_POSITIONS",
      422,
      "At least one eligible position is required for Hamilton distribution."
    );
  }

  let totalWeight = 0n;
  for (const item of inputs) {
    if (item.weight < 0n) {
      throw new BankingError(
        "HAMILTON_NEGATIVE_WEIGHT",
        422,
        `Position ${item.posId} has negative weight ${item.weight.toString(10)}.`
      );
    }
    totalWeight += item.weight;
  }

  if (totalWeight <= 0n) {
    throw new BankingError(
      "DIST_NO_ELIGIBLE_POSITIONS",
      422,
      "Total weighted unit-days across all positions must be > 0."
    );
  }

  const totalUnits = totalProfitMinor / stepMinor;

  const working: Array<{
    posId: string;
    weight: bigint;
    baseUnits: bigint;
    remainder: bigint;
    bonusUnit: bigint;
  }> = [];

  let sumUnits = 0n;
  for (const item of inputs) {
    const numerator = item.weight * totalUnits;
    const baseUnits = numerator / totalWeight;
    const remainder = numerator % totalWeight;
    sumUnits += baseUnits;
    working.push({
      posId: item.posId,
      weight: item.weight,
      baseUnits,
      remainder,
      bonusUnit: 0n,
    });
  }

  const leftoverUnits = totalUnits - sumUnits;

  // Sort by remainder DESC, then posId ASC (UTF-16 lexicographic)
  working.sort((a, b) => {
    if (a.remainder > b.remainder) return -1;
    if (a.remainder < b.remainder) return 1;
    return compareUtf16(a.posId, b.posId);
  });

  const leftoverCount = Number(leftoverUnits);
  for (let i = 0; i < leftoverCount && i < working.length; i++) {
    working[i].bonusUnit = 1n;
  }

  // Re-sort deterministically by posId ASC
  working.sort((a, b) => compareUtf16(a.posId, b.posId));

  let verifySum = 0n;
  const results: HamiltonAllocationResult[] = working.map((row) => {
    const allocatedUnits = row.baseUnits + row.bonusUnit;
    const payoutMinor = allocatedUnits * stepMinor;
    verifySum += payoutMinor;
    return {
      posId: row.posId,
      weight: row.weight,
      baseUnits: row.baseUnits,
      remainder: row.remainder,
      bonusUnit: row.bonusUnit,
      allocatedUnits,
      payoutMinor,
    };
  });

  if (verifySum !== totalProfitMinor) {
    throw new BankingError(
      "HAMILTON_SUM_INVARIANT_BREACH",
      500,
      `Hamilton allocation invariant failed: sum=${verifySum.toString(10)} !== totalProfitMinor=${totalProfitMinor.toString(10)}.`
    );
  }

  return results;
}

/**
 * Computes inclusive BigInt weighted unit-days for a position over [periodStartDate, periodEndDate].
 * End date is inclusive (+1 day) so single-day periods accrue positive weight.
 * Honors position.minimumActiveDays.
 */
export function computeWeightedUnitDays(
  position: PoolPositionDoc,
  periodStartDate: string,
  periodEndDate: string
): bigint {
  const periodDays = daysBetween(periodStartDate, periodEndDate) + 1;
  if (periodDays <= 0) {
    return 0n;
  }

  const startMs = parseUtcMidnightMs(periodStartDate);
  const endMs = parseUtcMidnightMs(periodEndDate);

  let totalWeight = 0n;
  let maxLotActiveDays = 0;

  for (const lot of position.lots) {
    const remainingMinor = BigInt(lot.remainingPrincipalMinor);
    if (remainingMinor <= 0n) continue;

    const lotSubMs = parseUtcMidnightMs(lot.subscribedDate);
    if (lotSubMs > endMs) continue;

    const effectiveStartMs = lotSubMs > startMs ? lotSubMs : startMs;
    const activeDays =
      Math.trunc((endMs - effectiveStartMs) / MS_PER_UTC_DAY) + 1;
    if (activeDays > 0) {
      if (activeDays > maxLotActiveDays) {
        maxLotActiveDays = activeDays;
      }
      totalWeight += remainingMinor * BigInt(activeDays);
    }
  }

  const minActiveDays = Math.max(0, position.minimumActiveDays ?? 0);
  if (minActiveDays > 0 && maxLotActiveDays < minActiveDays) {
    return 0n;
  }

  return totalWeight;
}
