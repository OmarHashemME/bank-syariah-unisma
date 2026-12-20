import "server-only";
import { randomUUID } from "node:crypto";
import type { Firestore } from "firebase-admin/firestore";
import { assertRole } from "@/lib/auth";
import type { ExecutionContext, TenantActiveMetaDoc } from "@/lib/context";
import { canonicalizeJson, sha256Hex } from "@/lib/crypto";
import { BankingError } from "@/lib/errors";
import {
  epochDoc,
  getFirebaseAdmin,
  tenantMetaDoc,
} from "@/lib/firebase-admin";
import { runMurabahaCobHook } from "@/modules/contracts/murabaha-lifecycle-ops";
import { buildAuditChainWrites } from "./command-pipeline";
import type {
  CommandSourceDoc,
  EodCobHook,
  EodCobHookResult,
} from "./types";

export const EOD_LEASE_TTL_MS = 120_000;

export interface ExtendedEodCobHookResult extends EodCobHookResult {
  remainingCount?: number;
  hasMore?: boolean;
}

export type ExtendedEodCobHook = (
  ctx: ExecutionContext,
  options?: { deadlineMs?: number }
) => Promise<ExtendedEodCobHookResult>;

export const EOD_COB_HOOKS: (EodCobHook | ExtendedEodCobHook)[] = [
  (ctx, options) => runMurabahaCobHook(ctx, options),
  // @SLOT:EOD_COB_HOOKS
];

export function addCalendarDaysIso(isoDate: string, days: number): string {
  const [y, m, d] = isoDate.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d + days));
  return dt.toISOString().slice(0, 10);
}

export interface AdvanceBusinessDayOptions {
  expectedBusinessDate?: string;
  deadlineMs?: number;
}

export interface AdvanceBusinessDayResult {
  commandId: string;
  previousBusinessDate: string;
  newBusinessDate: string;
  newCobDate: string;
  newDateEpoch: number;
  hookResults: ExtendedEodCobHookResult[];
}

export interface RecoverEodLockResult {
  recovered: boolean;
  status: TenantActiveMetaDoc["status"];
  businessDate: string;
}

/**
 * Multi-Transaction Direct Orchestrator (BUSINESS_DATE:ADVANCE).
 * Strictly non-nested:
 *   Tx 1 (CAS OPEN -> EOD_RUNNING with 120s lease TTL; auto-reclaims expired stale leases)
 *   -> Bounded per-contract EOD_COB_HOOKS (outside any Firestore transaction)
 *   -> Tx 2 (CAS EOD_RUNNING -> OPEN + clear lease + advance date + append hash-chained audit entry).
 * On hook error, runs a recovery transaction reverting status to OPEN without advancing businessDate.
 */
export async function advanceBusinessDay(
  ctx: ExecutionContext,
  depsOverride?: {
    db?: Firestore;
    hooks?: readonly (EodCobHook | ExtendedEodCobHook)[];
  },
  options?: AdvanceBusinessDayOptions
): Promise<AdvanceBusinessDayResult> {
  const db = depsOverride?.db ?? getFirebaseAdmin().db;
  const hooks = depsOverride?.hooks ?? EOD_COB_HOOKS;
  const activeRef = tenantMetaDoc(db, ctx.tenantId, "active");
  const commandId = `CMD-COB-${ctx.businessDate.replace(/-/g, "")}-${randomUUID()
    .slice(0, 8)
    .toUpperCase()}`;

  // --- STEP 1 (Tx 1): Atomic CAS OPEN (or expired EOD_RUNNING lease) -> EOD_RUNNING ---
  const { meta: lockedMeta, leaseExpiresAtIso } = await db.runTransaction(
    async (tx) => {
      const snap = await tx.get(activeRef);
      if (!snap.exists) {
        throw new BankingError(
          "TENANT_NOT_BOOTSTRAPPED",
          409,
          "Tenant meta/active missing."
        );
      }
      const meta = snap.data() as TenantActiveMetaDoc;

      if (
        options?.expectedBusinessDate &&
        meta.businessDate !== options.expectedBusinessDate
      ) {
        throw new BankingError(
          "BUSINESS_DATE_CHANGED",
          409,
          `Business date changed: expected ${options.expectedBusinessDate}, found ${meta.businessDate}.`
        );
      }

      const nowMs = Date.now();
      if (meta.status === "EOD_RUNNING") {
        const leaseExpired =
          typeof meta.eodLeaseExpiresAtIso === "string" &&
          meta.eodLeaseExpiresAtIso.length > 0 &&
          Date.parse(meta.eodLeaseExpiresAtIso) <= nowMs;
        if (!leaseExpired) {
          throw new BankingError(
            "EOD_ALREADY_RUNNING",
            409,
            `Cannot start COB advance: EOD is already running (lease expires at ${meta.eodLeaseExpiresAtIso ?? "unknown"}).`
          );
        }
      } else if (meta.status !== "OPEN") {
        throw new BankingError(
          "BUSINESS_DAY_NOT_OPEN",
          409,
          `Cannot start COB advance: current day status is ${meta.status}.`
        );
      }

      const nowIso = new Date(nowMs).toISOString();
      const leaseExpiresAtIso = new Date(nowMs + EOD_LEASE_TTL_MS).toISOString();

      tx.set(
        activeRef,
        {
          status: "EOD_RUNNING",
          eodLeaseExpiresAtIso: leaseExpiresAtIso,
          version: meta.version + 1,
          updatedAtIso: nowIso,
        },
        { merge: true }
      );
      return { meta, leaseExpiresAtIso };
    }
  );

  const releaseLeaseIfOwned = async (errorMessage: string): Promise<void> => {
    const auditHeadRef = epochDoc(
      db,
      ctx.tenantId,
      ctx.epochId,
      "meta",
      "audit_head"
    );
    const failedPayloadJson = canonicalizeJson({
      previousBusinessDate: lockedMeta.businessDate,
      errorMessage,
      completedHooks: hookResults,
    });
    const failedPayloadSha256 = sha256Hex(failedPayloadJson);

    await db.runTransaction(async (tx) => {
      const [snap, auditHeadSnap] = await tx.getAll(activeRef, auditHeadRef);
      if (snap.exists) {
        const cur = snap.data() as TenantActiveMetaDoc;
        if (
          cur.status === "EOD_RUNNING" &&
          cur.businessDate === lockedMeta.businessDate &&
          cur.eodLeaseExpiresAtIso === leaseExpiresAtIso
        ) {
          tx.set(
            activeRef,
            {
              status: "OPEN",
              eodLeaseExpiresAtIso: null,
              version: cur.version + 1,
              updatedAtIso: new Date().toISOString(),
            },
            { merge: true }
          );
        }
      }

      const auditWrites = buildAuditChainWrites(db, ctx, auditHeadSnap, {
        commandId,
        commandKey: "BUSINESS_DATE:ADVANCE",
        eventType: "FAILED",
        actorId: ctx.actorId,
        makerId: ctx.actorId,
        checkerId: null,
        officeId: ctx.officeId,
        businessDate: lockedMeta.businessDate,
        payloadSha256: failedPayloadSha256,
      });
      tx.set(auditWrites.auditLogRef, auditWrites.auditLogDoc);
      tx.set(auditWrites.auditHeadRef, auditWrites.auditHeadDoc);
    });
  };

  const hookResults: ExtendedEodCobHookResult[] = [];
  const cobExecutionCtx: ExecutionContext = {
    ...ctx,
    businessDate: lockedMeta.businessDate,
    cobDate: lockedMeta.cobDate,
    dayStatus: "EOD_RUNNING",
  };

  // --- STEP 2 (Between Transactions — Non-Nested): Execute Bounded Idempotent Hooks ---
  try {
    for (const hook of hooks) {
      const res = await (hook as ExtendedEodCobHook)(
        cobExecutionCtx,
        options?.deadlineMs !== undefined
          ? { deadlineMs: options.deadlineMs }
          : undefined
      );
      hookResults.push(res);
    }
  } catch (hookError: unknown) {
    const errorMessage =
      hookError instanceof Error
        ? hookError.message
        : "EOD COB hook failed; business day lock released.";

    await releaseLeaseIfOwned(errorMessage);
    throw new BankingError("COB_HOOK_EXECUTION_FAILED", 500, errorMessage);
  }

  const incompleteHooks = hookResults.filter(
    (res) => res.hasMore === true || (res.remainingCount ?? 0) > 0
  );
  if (incompleteHooks.length > 0) {
    const totalRemaining = incompleteHooks.reduce(
      (sum, res) => sum + (res.remainingCount ?? 0),
      0
    );
    const details = incompleteHooks
      .map(
        (res) =>
          `${res.hookName}: remaining=${res.remainingCount ?? "unknown"}`
      )
      .join(", ");
    const message = `COB incomplete (${totalRemaining > 0 ? `${totalRemaining} contract(s) remaining` : "more contracts remain"}; ${details}). Business date was not advanced; re-run COB to continue.`;
    await releaseLeaseIfOwned(message);
    throw new BankingError("COB_INCOMPLETE_RETRY_REQUIRED", 503, message);
  }

  // --- STEP 3 (Tx 2): Atomic CAS EOD_RUNNING -> OPEN, Clear Lease, Advance Date & Append Audit Chain ---
  const newBusinessDate = addCalendarDaysIso(lockedMeta.businessDate, 1);
  const newCobDate = lockedMeta.businessDate;
  const newDateEpoch = lockedMeta.dateEpoch + 1;
  const auditHeadRef = epochDoc(
    db,
    ctx.tenantId,
    ctx.epochId,
    "meta",
    "audit_head"
  );
  const commandRef = epochDoc(
    db,
    ctx.tenantId,
    ctx.epochId,
    "command_sources",
    commandId
  );

  const payloadJson = canonicalizeJson({
    previousBusinessDate: lockedMeta.businessDate,
    newBusinessDate,
    newCobDate,
    newDateEpoch,
    hookResults,
  });
  const payloadSha256 = sha256Hex(payloadJson);

  await db.runTransaction(async (tx) => {
    const [activeSnap, auditHeadSnap] = await tx.getAll(
      activeRef,
      auditHeadRef
    );
    if (!activeSnap.exists) {
      throw new BankingError(
        "TENANT_NOT_BOOTSTRAPPED",
        409,
        "Tenant meta/active missing during COB completion."
      );
    }
    const current = activeSnap.data() as TenantActiveMetaDoc;
    if (
      current.status !== "EOD_RUNNING" ||
      current.businessDate !== lockedMeta.businessDate ||
      current.eodLeaseExpiresAtIso !== leaseExpiresAtIso
    ) {
      throw new BankingError(
        "EOD_NOT_RUNNING",
        409,
        "EOD lease lost or business date changed during COB completion."
      );
    }

    const nowIso = new Date().toISOString();
    tx.set(
      activeRef,
      {
        businessDate: newBusinessDate,
        cobDate: newCobDate,
        dateEpoch: newDateEpoch,
        status: "OPEN",
        eodLeaseExpiresAtIso: null,
        version: current.version + 1,
        updatedAtIso: nowIso,
      },
      { merge: true }
    );

    const cmdDoc: CommandSourceDoc = {
      commandId,
      idempotencyKey: `COB-ADVANCE-${lockedMeta.businessDate}-${lockedMeta.dateEpoch}`,
      commandKey: "BUSINESS_DATE:ADVANCE",
      payloadJson,
      payloadSha256,
      makerId: ctx.actorId,
      checkerId: null,
      status: "PROCESSED",
      businessDate: lockedMeta.businessDate,
      officeId: ctx.officeId,
      tenantId: ctx.tenantId,
      amountMinor: null,
      assetCode: null,
      expectedVersion: null,
      resultBodyJson: payloadJson,
      rejectionReason: null,
      errorCode: null,
      errorMessage: null,
      submittedAtIso: nowIso,
      resolvedAtIso: nowIso,
      version: 1,
    };

    const auditWrites = buildAuditChainWrites(db, ctx, auditHeadSnap, {
      commandId,
      commandKey: "BUSINESS_DATE:ADVANCE",
      eventType: "ORCHESTRATOR_COMPLETED",
      actorId: ctx.actorId,
      makerId: ctx.actorId,
      checkerId: null,
      officeId: ctx.officeId,
      businessDate: newBusinessDate,
      payloadSha256,
    });

    tx.set(commandRef, cmdDoc);
    tx.set(auditWrites.auditLogRef, auditWrites.auditLogDoc);
    tx.set(auditWrites.auditHeadRef, auditWrites.auditHeadDoc);
  });

  return {
    commandId,
    previousBusinessDate: lockedMeta.businessDate,
    newBusinessDate,
    newCobDate,
    newDateEpoch,
    hookResults,
  };
}

/**
 * Explicit admin/checker recovery helper to reset a stuck EOD_RUNNING lock back to OPEN
 * with a hash-chained audit entry.
 */
export async function recoverStuckEodLock(
  ctx: ExecutionContext,
  dbOverride?: Firestore
): Promise<RecoverEodLockResult> {
  assertRole(ctx, ["ADMIN", "CHECKER"], "COB:RECOVER_EOD_LOCK");

  const db = dbOverride ?? getFirebaseAdmin().db;
  const activeRef = tenantMetaDoc(db, ctx.tenantId, "active");
  const auditHeadRef = epochDoc(
    db,
    ctx.tenantId,
    ctx.epochId,
    "meta",
    "audit_head"
  );

  return db.runTransaction(async (tx) => {
    const [activeSnap, auditHeadSnap] = await tx.getAll(
      activeRef,
      auditHeadRef
    );
    if (!activeSnap.exists) {
      throw new BankingError(
        "TENANT_NOT_BOOTSTRAPPED",
        409,
        "Tenant meta/active missing."
      );
    }

    const current = activeSnap.data() as TenantActiveMetaDoc;
    if (current.status !== "EOD_RUNNING") {
      return {
        recovered: false,
        status: current.status,
        businessDate: current.businessDate,
      };
    }

    const nowIso = new Date().toISOString();
    const commandId = `CMD-COB-RECOVER-${current.businessDate.replace(/-/g, "")}-${randomUUID()
      .slice(0, 8)
      .toUpperCase()}`;
    const payloadSha256 = sha256Hex(
      canonicalizeJson({
        previousStatus: current.status,
        previousLeaseExpiresAtIso: current.eodLeaseExpiresAtIso ?? null,
        businessDate: current.businessDate,
        recoveredBy: ctx.actorId,
      })
    );

    const auditWrites = buildAuditChainWrites(db, ctx, auditHeadSnap, {
      commandId,
      commandKey: "COB:RECOVER_EOD_LOCK",
      eventType: "ORCHESTRATOR_COMPLETED",
      actorId: ctx.actorId,
      makerId: ctx.actorId,
      checkerId: null,
      officeId: ctx.officeId,
      businessDate: current.businessDate,
      payloadSha256,
    });

    tx.set(
      activeRef,
      {
        status: "OPEN",
        eodLeaseExpiresAtIso: null,
        version: current.version + 1,
        updatedAtIso: nowIso,
      },
      { merge: true }
    );
    tx.set(auditWrites.auditLogRef, auditWrites.auditLogDoc);
    tx.set(auditWrites.auditHeadRef, auditWrites.auditHeadDoc);

    return {
      recovered: true,
      status: "OPEN",
      businessDate: current.businessDate,
    };
  });
}
