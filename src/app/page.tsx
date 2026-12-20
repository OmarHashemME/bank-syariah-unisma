import {
  getRequestExecutionContext,
  getShellBootstrapState,
} from "@/lib/context";
import { formatMinor, serializeBigInts } from "@/lib/money";
import type { DynamicBadgeKey } from "@/lib/registry/app-registry";
import { runReconciliationAudit } from "@/modules/reporting/reconciliation-service";
import { buildShariaBalanceSheetReport } from "@/modules/reporting/statements-service";
import {
  AppLauncherGrid,
  type ExecutiveKpiSummary,
} from "@/components/AppLauncherGrid";
import { ResetSeedGoldenButton } from "@/components/ResetSeedGoldenButton";

export const dynamic = "force-dynamic";

export default async function HomePage() {
  const bootstrap = await getShellBootstrapState();

  let reconciliationBadge = bootstrap.firestoreConnected ? "Live" : "Offline";
  let executiveKpis: ExecutiveKpiSummary = {
    connected: bootstrap.firestoreConnected,
    epochId: bootstrap.snapshot.epochId,
    businessDate: bootstrap.snapshot.businessDate,
    netAssetsDisplay: "—",
    vaultUsdDisplay: "—",
    vaultGoldDisplay: "—",
    goldCoverageOk: false,
    activeFinancingDisplay: "—",
    reconciliationPassed: 0,
    reconciliationTotal: 16,
    reconciliationAllPassed: false,
    balanceSheetBalanced: false,
    pendingApprovalsCount: bootstrap.snapshot.pendingApprovalCount,
  };

  if (bootstrap.firestoreConnected) {
    try {
      const ctx = await getRequestExecutionContext();
      const [audit, bs] = await Promise.all([
        runReconciliationAudit(ctx, ctx.officeId),
        buildShariaBalanceSheetReport(ctx, ctx.officeId),
      ]);
      reconciliationBadge =
        audit.passedCount === audit.totalCount && audit.allPassed
          ? `${audit.passedCount}/${audit.totalCount} ZERO VARIANCE`
          : `${audit.passedCount}/${audit.totalCount} VARIANCE`;

      const findRowGl = (code: string): bigint =>
        audit.rows.find((r) => r.checkCode === code)?.glBalanceMinor ?? 0n;

      const vaultUsdMinor = findRowGl("RECON_TELLER_VAULT");
      const mrbPrinMinor = findRowGl("RECON_MRB_PRIN");
      const salamAdvMinor = findRowGl("RECON_SALAM_ADV");
      const vaultRowFallback =
        vaultUsdMinor > 0n ? vaultUsdMinor : findRowGl("RECON_VAULT_CASH");

      executiveKpis = {
        connected: true,
        epochId: ctx.epochId,
        businessDate: ctx.businessDate,
        netAssetsDisplay: formatMinor(bs.netAssetsMinor, "USD"),
        vaultUsdDisplay: formatMinor(vaultRowFallback, "USD"),
        vaultGoldDisplay: formatMinor(audit.goldReserveDetail.vaultGoldMinor, "GOLD_G"),
        goldCoverageOk: audit.goldReserveCoverageOk,
        activeFinancingDisplay: formatMinor(mrbPrinMinor + salamAdvMinor, "USD"),
        reconciliationPassed: audit.passedCount,
        reconciliationTotal: audit.totalCount,
        reconciliationAllPassed: audit.allPassed,
        balanceSheetBalanced: bs.balanced,
        pendingApprovalsCount: bootstrap.snapshot.pendingApprovalCount,
      };
    } catch {
      reconciliationBadge = "Live";
    }
  }

  const badgeMap: Partial<Record<DynamicBadgeKey, number | string>> = {
    PENDING_APPROVALS_COUNT: bootstrap.snapshot.pendingApprovalCount,
    RECONCILIATION_HEALTH: reconciliationBadge,
  };

  return (
    <div className="bg-[#F8F9FA] text-[#212529]">
      <AppLauncherGrid
        badgeMap={serializeBigInts(badgeMap)}
        executiveKpis={executiveKpis}
        resetSeedSlot={
          <ResetSeedGoldenButton
            currentEpochId={bootstrap.snapshot.epochId}
            actorRole={bootstrap.snapshot.role}
          />
        }
      />
    </div>
  );
}
