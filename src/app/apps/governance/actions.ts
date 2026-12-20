"use server";

import { randomUUID } from "node:crypto";
import { revalidatePath } from "next/cache";
import {
  assertRole,
  getAllowedRolesForCommand,
  type ActorId,
  type ActorRole,
} from "@/lib/auth";
import { getExecutionContext } from "@/lib/context";
import {
  serializeBankingError,
  type SerializedBankingError,
} from "@/lib/errors";
import {
  parseMinor,
  serializeBigInts,
  type AssetCode,
  type SerializedBigInts,
} from "@/lib/money";
import type { BusinessDayStatus } from "@/lib/registry/app-registry";
import {
  advanceBusinessDay,
  EOD_COB_HOOKS,
  recoverStuckEodLock,
  type AdvanceBusinessDayResult,
  type RecoverEodLockResult,
} from "@/modules/governance/business-date-service";
import {
  approveCommand,
  dispatchCommand,
  listCommandSources,
  loadAuditLogsAndVerifyChain,
  rejectCommand,
  verifyAuditHashChain,
} from "@/modules/governance/command-pipeline";
import {
  listGlClosures,
  type CreateGlClosurePayload,
  type DeleteGlClosurePayload,
} from "@/modules/governance/gl-closure-service";
import {
  listMakerCheckerConfigs,
  seedMakerCheckerConfigs,
} from "@/modules/governance/maker-checker-config";
import type {
  AuditChainVerificationResult,
  CommandAuditLogDoc,
  CommandSourceDoc,
  GlClosureDoc,
  GlClosureLatestSentinelDoc,
  MakerCheckerConfigDoc,
  MakerCheckerPolicyMode,
  UpdateMakerCheckerConfigPayload,
} from "@/modules/governance/types";

export type GovernanceActionResult<T> =
  | { readonly ok: true; readonly data: SerializedBigInts<T> }
  | SerializedBankingError;

export interface GovernanceWorkbenchPayload {
  readonly tenantId: string;
  readonly epochId: string;
  readonly officeId: string;
  readonly actorId: ActorId;
  readonly role: ActorRole;
  readonly businessDate: string;
  readonly cobDate: string;
  readonly dateEpoch: number;
  readonly dayStatus: BusinessDayStatus;
  readonly commands: CommandSourceDoc[];
  readonly pendingCount: number;
  readonly auditLogs: CommandAuditLogDoc[];
  readonly auditVerification: AuditChainVerificationResult;
  readonly closures: GlClosureDoc[];
  readonly latestByOffice: Record<string, GlClosureLatestSentinelDoc>;
  readonly policies: MakerCheckerConfigDoc[];
  readonly persistedPolicyCount: number;
  readonly registeredCobHooksCount: number;
}

export async function getGovernanceWorkbenchDataAction(): Promise<
  GovernanceActionResult<GovernanceWorkbenchPayload>
> {
  try {
    const ctx = await getExecutionContext();
    const [commands, auditBundle, closureData, policyData] =
      await Promise.all([
        listCommandSources(ctx, { limit: 150 }),
        loadAuditLogsAndVerifyChain(ctx, 150),
        listGlClosures(ctx),
        listMakerCheckerConfigs(ctx),
      ]);
    const { auditLogs, auditVerification } = auditBundle;

    const pendingCount = commands.filter(
      (c) => c.status === "AWAITING_APPROVAL"
    ).length;

    return {
      ok: true,
      data: serializeBigInts({
        tenantId: ctx.tenantId,
        epochId: ctx.epochId,
        officeId: ctx.officeId,
        actorId: ctx.actorId,
        role: ctx.role,
        businessDate: ctx.businessDate,
        cobDate: ctx.cobDate,
        dateEpoch: ctx.dateEpoch,
        dayStatus: ctx.dayStatus,
        commands,
        pendingCount,
        auditLogs,
        auditVerification,
        closures: closureData.closures,
        latestByOffice: closureData.latestByOffice,
        policies: policyData.configs,
        persistedPolicyCount: policyData.persistedCount,
        registeredCobHooksCount: EOD_COB_HOOKS.length,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function approveCommandAction(commandId: string): Promise<
  GovernanceActionResult<{
    commandId: string;
    status: "PROCESSED";
    result: unknown;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(ctx, ["CHECKER", "ADMIN"], "COMMAND:APPROVE");
    const res = await approveCommand(ctx, commandId.trim());
    revalidatePath("/apps/ledger");
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(res),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function rejectCommandAction(
  commandId: string,
  reason: string
): Promise<
  GovernanceActionResult<{
    commandId: string;
    status: "REJECTED";
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(ctx, ["CHECKER", "ADMIN"], "COMMAND:REJECT");
    const res = await rejectCommand(ctx, commandId.trim(), reason);
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(res),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function verifyAuditHashChainAction(): Promise<
  GovernanceActionResult<AuditChainVerificationResult>
> {
  try {
    const ctx = await getExecutionContext();
    const res = await verifyAuditHashChain(ctx);
    return {
      ok: true,
      data: serializeBigInts(res),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function createGlClosureAction(input: {
  officeId?: string;
  closingDate: string;
  comments?: string;
  idempotencyKey?: string;
}): Promise<
  GovernanceActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    result?: { closureId: string; officeId: string; latestClosingDate: string };
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("GL_CLOSURE:CREATE"),
      "GL_CLOSURE:CREATE"
    );
    const targetOfficeId = input.officeId?.trim() || ctx.officeId;
    if (targetOfficeId !== ctx.officeId) {
      assertRole(ctx, ["ADMIN"], "CROSS_OFFICE_MUTATION");
    }
    const payload: CreateGlClosurePayload = {
      officeId: targetOfficeId,
      closingDate: input.closingDate.trim(),
      comments: input.comments?.trim() || null,
    };
    const res = await dispatchCommand<
      CreateGlClosurePayload,
      { closureId: string; officeId: string; latestClosingDate: string }
    >(ctx, "GL_CLOSURE:CREATE", payload, {
      idempotencyKey:
        input.idempotencyKey?.trim() || `GLCLOSE-CREATE-${randomUUID()}`,
    });
    revalidatePath("/apps/ledger");
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts({
        commandId: res.commandId,
        status: res.status,
        result: res.result,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function deleteGlClosureAction(input: {
  officeId: string;
  closingDate: string;
  idempotencyKey?: string;
}): Promise<
  GovernanceActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    result?: {
      reopenedClosureId: string;
      officeId: string;
      newLatestClosingDate: string | null;
    };
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("GL_CLOSURE:DELETE"),
      "GL_CLOSURE:DELETE"
    );
    const targetOfficeId = input.officeId?.trim() || ctx.officeId;
    if (targetOfficeId !== ctx.officeId) {
      assertRole(ctx, ["ADMIN"], "CROSS_OFFICE_MUTATION");
    }
    const payload: DeleteGlClosurePayload = {
      officeId: targetOfficeId,
      closingDate: input.closingDate.trim(),
    };
    const res = await dispatchCommand<
      DeleteGlClosurePayload,
      {
        reopenedClosureId: string;
        officeId: string;
        newLatestClosingDate: string | null;
      }
    >(ctx, "GL_CLOSURE:DELETE", payload, {
      idempotencyKey:
        input.idempotencyKey?.trim() || `GLCLOSE-DELETE-${randomUUID()}`,
    });
    revalidatePath("/apps/ledger");
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts({
        commandId: res.commandId,
        status: res.status,
        result: res.result,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function advanceBusinessDayAction(input?: {
  expectedBusinessDate?: string;
}): Promise<GovernanceActionResult<AdvanceBusinessDayResult>> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("BUSINESS_DATE:ADVANCE"),
      "BUSINESS_DATE:ADVANCE"
    );
    const res = await advanceBusinessDay(ctx, undefined, {
      expectedBusinessDate: input?.expectedBusinessDate,
    });
    revalidatePath("/apps/ledger");
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(res),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function recoverStuckEodLockAction(): Promise<
  GovernanceActionResult<RecoverEodLockResult>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(ctx, ["ADMIN", "CHECKER"], "COB:RECOVER_EOD_LOCK");
    const res = await recoverStuckEodLock(ctx);
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(res),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function seedMakerCheckerConfigsAction(): Promise<
  GovernanceActionResult<{
    seededCount: number;
    existingCount: number;
    totalCount: number;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(ctx, ["ADMIN", "CHECKER"], "MAKER_CHECKER:SEED_CONFIGS");
    const res = await seedMakerCheckerConfigs(ctx);
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(res),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function updateMakerCheckerConfigAction(input: {
  commandKey: string;
  policyMode: MakerCheckerPolicyMode;
  thresholdDecimal: string;
  thresholdAsset?: AssetCode;
  idempotencyKey?: string;
}): Promise<
  GovernanceActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    result?: MakerCheckerConfigDoc;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MAKER_CHECKER:UPDATE_CONFIG"),
      "MAKER_CHECKER:UPDATE_CONFIG"
    );
    const asset: AssetCode = input.thresholdAsset ?? "USD";
    const thresholdMinor =
      input.policyMode === "THRESHOLD_GATED"
        ? parseMinor(input.thresholdDecimal, asset)
        : 0n;

    const payload: UpdateMakerCheckerConfigPayload = {
      commandKey: input.commandKey.trim(),
      policyMode: input.policyMode,
      thresholdMinor: thresholdMinor.toString(10),
      thresholdAsset: asset,
    };

    const res = await dispatchCommand<
      UpdateMakerCheckerConfigPayload,
      MakerCheckerConfigDoc
    >(ctx, "MAKER_CHECKER:UPDATE_CONFIG", payload, {
      idempotencyKey:
        input.idempotencyKey?.trim() || `MC-UPDATE-${randomUUID()}`,
    });
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts({
        commandId: res.commandId,
        status: res.status,
        result: res.result,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}
