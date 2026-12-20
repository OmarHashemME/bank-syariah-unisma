"use server";

import { revalidatePath } from "next/cache";
import {
  assertRole,
  getDemoActorSession,
  setDemoActorCookie,
  type ActorId,
  type ActorSession,
} from "@/lib/auth";
import {
  getCoreInspectorSnapshot,
  getExecutionContext,
  rotateDemoEpoch,
  DEFAULT_TENANT_ID,
} from "@/lib/context";
import {
  BankingError,
  serializeBankingError,
  type SerializedBankingError,
} from "@/lib/errors";
import { serializeBigInts, type SerializedBigInts } from "@/lib/money";
import type { CoreInspectorSnapshotDto } from "@/lib/registry/app-registry";
import { resetAndSeedGoldenEpoch } from "@/modules/demo/golden-seeder";
import type { GoldenSeedSummary } from "@/modules/demo/types";

export type ActionResult<T> =
  | { readonly ok: true; readonly data: SerializedBigInts<T> }
  | SerializedBankingError;

function assertDemoSwitcherEnabled(): void {
  const flag = process.env.ENABLE_DEMO_SWITCHER?.trim().toLowerCase();
  if (flag === "false") {
    throw new BankingError(
      "DEMO_SWITCHER_DISABLED",
      403,
      "Demo actor/office switching is disabled."
    );
  }
  if (process.env.NODE_ENV === "production" && flag !== "true") {
    throw new BankingError(
      "DEMO_SWITCHER_DISABLED",
      403,
      "Demo actor/office switching is disabled in production unless ENABLE_DEMO_SWITCHER=true."
    );
  }
}

export async function switchDemoActorAction(
  actorId: ActorId,
  officeId?: string
): Promise<ActionResult<ActorSession>> {
  try {
    assertDemoSwitcherEnabled();
    const session = await setDemoActorCookie(actorId, officeId);
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(session),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function switchDemoOfficeAction(
  officeId: string
): Promise<ActionResult<ActorSession>> {
  try {
    assertDemoSwitcherEnabled();
    const current = await getDemoActorSession({ strict: true });
    const session = await setDemoActorCookie(current.actorId, officeId);
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(session),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function rotateDemoEpochAction(
  expectedEpochId?: string
): Promise<
  ActionResult<{
    previousEpochId: string;
    newEpochId: string;
    businessDate: string;
    cobDate: string;
    dateEpoch: number;
    version: number;
  }>
> {
  try {
    const ctx = await getExecutionContext(DEFAULT_TENANT_ID);
    assertRole(ctx, ["ADMIN", "CHECKER"], "DEMO_EPOCH:ROTATE");
    const result = await rotateDemoEpoch(DEFAULT_TENANT_ID, expectedEpochId);
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(result),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function resetAndSeedGoldenEpochAction(
  expectedEpochId?: string
): Promise<ActionResult<GoldenSeedSummary>> {
  try {
    const ctx = await getExecutionContext(DEFAULT_TENANT_ID);
    assertRole(
      ctx,
      ["ADMIN", "CHECKER", "MAKER"],
      "DEMO_EPOCH:RESET_AND_SEED_GOLDEN"
    );
    const result = await resetAndSeedGoldenEpoch(
      DEFAULT_TENANT_ID,
      expectedEpochId
    );
    revalidatePath("/", "layout");
    return {
      ok: true,
      data: serializeBigInts(result),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function getInspectorSnapshotAction(): Promise<
  ActionResult<CoreInspectorSnapshotDto>
> {
  try {
    const snapshot = await getCoreInspectorSnapshot(DEFAULT_TENANT_ID);
    return {
      ok: true,
      data: serializeBigInts(snapshot),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}
