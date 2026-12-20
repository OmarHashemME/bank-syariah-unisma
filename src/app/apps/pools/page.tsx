import { getRequestExecutionContext } from "@/lib/context";
import { loadPoolsWorkbenchState } from "./loaders";
import { PoolsWorkbench, type PoolsWorkbenchState } from "./PoolsWorkbench";

export const dynamic = "force-dynamic";

export default async function PoolsPage() {
  let initialData: PoolsWorkbenchState = {
    tenantId: "default",
    epochId: "ep_001",
    officeId: "HO-001",
    actorId: "maker_omar",
    role: "MAKER",
    businessDate: "2026-01-16",
    dayStatus: "OPEN",
    positions: [],
    runs: [],
    items: [],
    activeParties: [],
    activeUsdDeposits: [],
    glSummary: {
      dstPoolGlCode: "3110",
      dstExpenseGlCode: "5220",
      dstClearingGlCode: "2230",
      eqPaidInGlCode: "3210",
      eqDividendGlCode: "3230",
      eqClearingGlCode: "2230",
    },
  };
  let initialError: string | null = null;

  try {
    const ctx = await getRequestExecutionContext();
    initialData = (await loadPoolsWorkbenchState(
      ctx
    )) as unknown as PoolsWorkbenchState;
  } catch (err: unknown) {
    initialError =
      err instanceof Error
        ? err.message
        : "Unable to load Investment Pools data from Firestore.";
  }

  return (
    <PoolsWorkbench
      key={`${initialData.epochId}:${initialData.actorId}:${initialData.officeId}:${initialData.businessDate}:${initialData.dayStatus}`}
      initialData={initialData}
      initialError={initialError}
    />
  );
}
