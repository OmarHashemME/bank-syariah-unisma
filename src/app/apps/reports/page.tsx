import { getRequestExecutionContext } from "@/lib/context";
import {
  loadReportsWorkbenchState,
  type SerializedReportsWorkbenchState,
} from "./loaders";
import { ReportsWorkbench } from "./ReportsWorkbench";

export const dynamic = "force-dynamic";

interface ReportsPageProps {
  searchParams?: Promise<{ scope?: string; tab?: string }>;
}

const VALID_REPORT_TABS = new Set([
  "overview",
  "reconciliation",
  "trial_balance",
  "balance_sheet",
  "income_statement",
  "par_aging",
  "golden_vectors",
]);

export default async function ReportsPage({ searchParams }: ReportsPageProps) {
  const resolvedParams = searchParams ? await searchParams : {};
  const requestedScope =
    typeof resolvedParams?.scope === "string" &&
    resolvedParams.scope.trim().length > 0
      ? resolvedParams.scope.trim()
      : undefined;
  const requestedTab =
    typeof resolvedParams?.tab === "string" &&
    VALID_REPORT_TABS.has(resolvedParams.tab.trim())
      ? resolvedParams.tab.trim()
      : undefined;

  let initialData: SerializedReportsWorkbenchState | null = null;
  let initialError: string | null = null;
  let fallbackKey = "ep_001:maker_omar:HO-001:2026-01-15:OPEN:HO-001";

  try {
    const ctx = await getRequestExecutionContext();
    const canViewCrossOffice =
      ctx.role === "ADMIN" ||
      ctx.role === "CHECKER" ||
      ctx.role === "AUDITOR" ||
      ctx.officeId === "HO-001";
    const effectiveScope =
      requestedScope && (canViewCrossOffice || requestedScope === ctx.officeId)
        ? requestedScope
        : ctx.officeId;
    fallbackKey = `${ctx.epochId}:${ctx.actorId}:${ctx.officeId}:${ctx.businessDate}:${ctx.dayStatus}:${effectiveScope}`;
    initialData = await loadReportsWorkbenchState(ctx, effectiveScope);
  } catch (err: unknown) {
    initialError =
      err instanceof Error
        ? err.message
        : "Unable to load Financial Reports & Reconciliation data from Firestore.";
  }

  const compositeKey = initialData
    ? `${initialData.epochId}:${initialData.actorId}:${initialData.officeId}:${initialData.businessDate}:${initialData.dayStatus}:${initialData.officeScope}`
    : fallbackKey;

  return (
    <ReportsWorkbench
      key={`${compositeKey}:${requestedTab ?? "overview"}`}
      initialData={initialData}
      initialError={initialError}
      officeScope={initialData?.officeScope ?? requestedScope ?? "HO-001"}
      initialTab={requestedTab}
    />
  );
}
