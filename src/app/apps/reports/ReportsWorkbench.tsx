"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import {
  AlertTriangle,
  ArrowRight,
  Building2,
  ClipboardCheck,
  FileSpreadsheet,
  FlaskConical,
  Globe,
  LayoutDashboard,
  RefreshCw,
  Scale,
  ShieldCheck,
  TrendingUp,
} from "lucide-react";
import { formatMinor, type AssetCode } from "@/lib/money";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import type { SerializedReportsWorkbenchState } from "./loaders";

type ReportTab =
  | "overview"
  | "reconciliation"
  | "trial_balance"
  | "balance_sheet"
  | "income_statement"
  | "par_aging"
  | "golden_vectors";

interface GoldenVectorDto {
  vectorId: string;
  module: string;
  name: string;
  status: "PASS" | "FAIL";
  passed: boolean;
  expected: string;
  actual: string;
  assertionDetail: string;
}

interface GoldenVectorReportDto {
  ok: boolean;
  status: "PASS" | "FAIL";
  executedAt: string;
  totalVectors: number;
  passed: number;
  passedVectors: number;
  failed: number;
  failedVectors: number;
  vectors: GoldenVectorDto[];
}

interface RollupNodeDto {
  glCode: string;
  name: string;
  parentId: string | null;
  classification: string;
  usage: string;
  normalSide: string;
  isContraAsset: boolean;
  ownDebitMinor: string;
  ownCreditMinor: string;
  ownNetBalanceMinor: string;
  ownSignedContributionMinor: string;
  debitTotalMinor: string;
  creditTotalMinor: string;
  netBalanceMinor: string;
  signedContributionMinor: string;
  children: RollupNodeDto[];
}

interface ReportsWorkbenchProps {
  initialData: SerializedReportsWorkbenchState | null;
  initialError: string | null;
  officeScope: string;
  initialTab?: string;
}

function fmt(minorStr: string | undefined, asset: AssetCode): string {
  try {
    return formatMinor(BigInt(minorStr ?? "0"), asset);
  } catch {
    return "—";
  }
}

function flattenTree(
  nodes: readonly RollupNodeDto[],
  depth = 0,
  out: Array<{ node: RollupNodeDto; depth: number }> = []
): Array<{ node: RollupNodeDto; depth: number }> {
  for (const node of nodes) {
    out.push({ node, depth });
    if (node.children && node.children.length > 0) {
      flattenTree(node.children, depth + 1, out);
    }
  }
  return out;
}

function assetFooterTone(asset: AssetCode): string {
  if (asset === "GOLD_G") {
    return "bg-[rgba(180,130,44,0.14)] text-[#8a5a00]";
  }
  if (asset === "SPEC_UNIT") {
    return "bg-[rgba(10,92,86,0.10)] text-[#0a5c56]";
  }
  return "bg-[#f8f9fa] text-[#0f172a]";
}

const VALID_REP_TABS: readonly ReportTab[] = [
  "overview",
  "reconciliation",
  "trial_balance",
  "balance_sheet",
  "income_statement",
  "par_aging",
  "golden_vectors",
];

export function ReportsWorkbench({
  initialData,
  initialError,
  officeScope,
  initialTab,
}: ReportsWorkbenchProps) {
  const router = useRouter();
  const [isPending, startTransition] = useTransition();
  const resolvedInitialTab: ReportTab =
    initialTab && VALID_REP_TABS.includes(initialTab as ReportTab)
      ? (initialTab as ReportTab)
      : "overview";
  const [activeTab, setActiveTab] = useState<ReportTab>(resolvedInitialTab);
  useSyncAppSubMenu(activeTab, setActiveTab);
  const [tbAsset, setTbAsset] = useState<AssetCode>("USD");
  const [goldenReport, setGoldenReport] =
    useState<GoldenVectorReportDto | null>(null);
  const [goldenLoading, setGoldenLoading] = useState(false);
  const [goldenError, setGoldenError] = useState<string | null>(null);

  const handleRunGoldenVectors = async () => {
    setActiveTab("golden_vectors");
    setGoldenLoading(true);
    setGoldenError(null);
    try {
      const res = await fetch("/api/health/golden-vectors", {
        cache: "no-store",
      });
      const data = (await res.json()) as GoldenVectorReportDto & {
        message?: string;
      };
      if (data && Array.isArray(data.vectors)) {
        setGoldenReport(data);
        if (!res.ok) {
          setGoldenError(
            `${data.failedVectors ?? data.failed} golden vector(s) failed.`
          );
        }
      } else {
        setGoldenError(data?.message ?? `HTTP ${res.status}`);
      }
    } catch (err: unknown) {
      setGoldenError(
        err instanceof Error ? err.message : "Failed to run golden vectors."
      );
    } finally {
      setGoldenLoading(false);
    }
  };

  const handleScopeChange = (nextScope: string) => {
    startTransition(() => {
      router.push(
        `/apps/reports?scope=${encodeURIComponent(nextScope)}&tab=${encodeURIComponent(activeTab)}`
      );
    });
  };

  const handleRefresh = () => {
    startTransition(() => {
      router.refresh();
    });
  };

  if (initialError && !initialData) {
    return (
      <div className="min-h-full bg-[#f8f9fa] p-6">
        <div className="rounded-md border border-[#f59e0b]/40 bg-[rgba(245,158,11,0.12)] p-5 text-[#0f172a]">
          <div className="flex items-start gap-3">
            <AlertTriangle className="h-5 w-5 shrink-0 text-[#9a6b01]" aria-hidden="true" />
            <div className="space-y-1">
              <h1 className="text-sm font-semibold">
                Reports &amp; Audit Unavailable
              </h1>
              <p className="text-xs text-[#334155]">{initialError}</p>
            </div>
          </div>
        </div>
      </div>
    );
  }

  if (!initialData) {
    return null;
  }

  const {
    trialBalance,
    balanceSheet,
    incomeStatement,
    parAging,
    reconciliation,
  } = initialData;

  const isAllScope = officeScope === "ALL";
  const selectedTbSection =
    trialBalance.sections.find((s) => s.assetCode === tbAsset) ??
    trialBalance.sections[0];
  const tbFlatRows = selectedTbSection
    ? flattenTree(selectedTbSection.rows)
    : [];

  const tabs: Array<{
    id: ReportTab;
    label: string;
    icon: typeof ClipboardCheck;
    badge?: string;
    badgeStatus?: string;
  }> = [
    {
      id: "overview",
      label: "Overview",
      icon: LayoutDashboard,
    },
    {
      id: "trial_balance",
      label: "Trial Balance",
      icon: Scale,
      badge: trialBalance.allAssetsBalanced ? "BALANCED" : "DIFF",
      badgeStatus: trialBalance.allAssetsBalanced ? "BALANCED" : "VARIANCE",
    },
    {
      id: "balance_sheet",
      label: "Sharia Balance Sheet",
      icon: FileSpreadsheet,
      badge: balanceSheet.balanced ? "BALANCED" : "DIFF",
      badgeStatus: balanceSheet.balanced ? "BALANCED" : "VARIANCE",
    },
    {
      id: "income_statement",
      label: "Income Statement",
      icon: TrendingUp,
      badge: incomeStatement.charityExcludedVerified ? "SHARIAH OK" : "CHECK",
      badgeStatus: incomeStatement.charityExcludedVerified ? "VERIFIED" : "VARIANCE",
    },
    {
      id: "par_aging",
      label: "PAR Aging",
      icon: ShieldCheck,
      badge: parAging.allowanceReconciled ? "RECON" : "DIFF",
      badgeStatus: parAging.allowanceReconciled ? "MATCHED" : "VARIANCE",
    },
    {
      id: "reconciliation",
      label: "16-Row Reconciliation",
      icon: ClipboardCheck,
      badge: `${reconciliation.passedCount}/${reconciliation.totalCount}`,
      badgeStatus: reconciliation.allPassed ? "PASS" : "FAIL",
    },
    {
      id: "golden_vectors",
      label: "58 Golden Vectors",
      icon: FlaskConical,
      badge: goldenReport
        ? `${goldenReport.passedVectors}/${goldenReport.totalVectors} ${goldenReport.ok ? "PASS" : "FAIL"}`
        : "58 TESTS",
      badgeStatus: goldenReport ? (goldenReport.ok ? "PASS" : "FAIL") : "STAGED",
    },
  ];

  return (
    <div className="min-h-full bg-[#f8f9fa] text-[#0f172a]">
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          {
            label:
              activeTab === "par_aging"
                ? "Risk & Kolektibilitas"
                : "Reporting & OJK",
          },
          {
            label:
              activeTab === "overview"
                ? "Overview"
                : activeTab === "reconciliation"
                  ? "Reconciliation"
                  : activeTab === "trial_balance"
                    ? "Trial Balance"
                    : activeTab === "balance_sheet"
                      ? "Balance Sheet"
                      : activeTab === "income_statement"
                        ? "Income"
                        : activeTab === "par_aging"
                          ? "PAR Aging"
                          : "58 Vectors",
          },
        ]}
        rightSlot={
          <div className="flex flex-wrap items-center gap-2">
            <div className="inline-flex rounded-md border border-[#ced4da] bg-[#f8f9fa] p-0.5">
              <button
                type="button"
                disabled={isPending}
                onClick={() => handleScopeChange(initialData.officeId)}
                className={`inline-flex h-[27px] items-center gap-1 rounded px-2.5 text-xs font-medium transition-colors ${
                  !isAllScope
                    ? "bg-white text-[#0f172a] shadow-sm"
                    : "text-[#334155] hover:text-[#0f172a]"
                }`}
              >
                <Building2 className="h-3.5 w-3.5" aria-hidden="true" />
                {initialData.officeId}
              </button>
              <button
                type="button"
                disabled={isPending}
                onClick={() => handleScopeChange("ALL")}
                className={`inline-flex h-[27px] items-center gap-1 rounded px-2.5 text-xs font-medium transition-colors ${
                  isAllScope
                    ? "bg-white text-[#0f172a] shadow-sm"
                    : "text-[#334155] hover:text-[#0f172a]"
                }`}
              >
                <Globe className="h-3.5 w-3.5" aria-hidden="true" />
                All Offices
              </button>
            </div>

            <button
              type="button"
              disabled={goldenLoading}
              onClick={handleRunGoldenVectors}
              className="inline-flex h-[34px] items-center gap-1.5 rounded-md bg-[#0f4c3a] px-3 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:opacity-50 whitespace-nowrap"
            >
              <FlaskConical
                className={`h-3.5 w-3.5 ${goldenLoading ? "animate-pulse" : ""}`}
                aria-hidden="true"
              />
              {goldenLoading ? "Running Vectors..." : "Run Live Golden Vectors"}
            </button>
          </div>
        }
      />

      {/* Sticky Report Tab Switcher Bar (mobile/tablet only; desktop uses Odoo 19 top bar) */}
      <div className="sticky top-[102px] z-10 flex flex-wrap items-center gap-1 border-b border-[#dee2e6] bg-white px-4 py-1.5 lg:hidden">
        {tabs.map((tab) => {
          const Icon = tab.icon;
          const active = activeTab === tab.id;
          return (
            <button
              key={tab.id}
              type="button"
              onClick={() => setActiveTab(tab.id)}
              className={`inline-flex h-[31px] items-center gap-1.5 rounded-md border px-2.5 text-xs font-semibold transition-colors whitespace-nowrap ${
                active
                  ? "border-[#0f4c3a] bg-[#e6f0ec] text-[#0f4c3a]"
                  : "border-transparent bg-transparent text-[#334155] hover:border-[#dee2e6] hover:bg-[#f8f9fa] hover:text-[#0f172a]"
              }`}
            >
              <Icon className="h-3.5 w-3.5" aria-hidden="true" />
              <span>{tab.label}</span>
              {tab.badge && tab.badgeStatus && (
                <StatusBadge
                  status={tab.badgeStatus}
                  label={tab.badge}
                  className="text-[10px] px-1.5 py-0"
                />
              )}
            </button>
          );
        })}
      </div>

      <div className="space-y-5 p-4 lg:p-6">
        {initialError && (
          <div className="rounded-md border border-[#f59e0b]/40 bg-[rgba(245,158,11,0.12)] px-4 py-3 text-xs text-[#0f172a]">
            {initialError}
          </div>
        )}

        {/* OVERVIEW LANDING TAB */}
        {activeTab === "overview" && (
          <div className="space-y-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-5">
              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0f4c3a] bg-white p-4">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Reconciliation Suite
                </div>
                <div className="mt-1.5 flex items-center justify-between gap-2">
                  <span className="font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                    {reconciliation.passedCount}/{reconciliation.totalCount}
                  </span>
                  <StatusBadge status={reconciliation.allPassed ? "ZERO VARIANCE" : "VARIANCE"} />
                </div>
                <div className="mt-1 font-mono text-[11px] text-[#5b646c] mizan-tabular">
                  {reconciliation.maxAbsVarianceMinor === "0"
                    ? "Max Variance: $0.00"
                    : `Max Variance: ${reconciliation.maxAbsVarianceMinor} minor`}
                </div>
              </div>

              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0a5c56] bg-white p-4">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Net Assets (USD)
                </div>
                <div className="mt-1.5 text-right font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                  {fmt(balanceSheet.netAssetsMinor, "USD")}
                </div>
                <div className="mt-1 font-mono text-[11px] text-[#5b646c] mizan-tabular">
                  BS &Delta;: {fmt(balanceSheet.balanceSheetDeltaMinor, "USD")}
                </div>
              </div>

              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0f4c3a] bg-white p-4">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Net Operating Surplus
                </div>
                <div className="mt-1.5 text-right font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                  {fmt(incomeStatement.netOperatingSurplusMinor, "USD")}
                </div>
                <div className="mt-1 text-[11px] text-[#5b646c]">4000 &minus; 5000 (excl. 2410/2420)</div>
              </div>

              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0a5c56] bg-white p-4">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Charity Funds (Liability)
                </div>
                <div className="mt-1.5 text-right font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                  {fmt(incomeStatement.charityFundsStatement.totalCharityFundsMinor, "USD")}
                </div>
                <div className="mt-1 text-[11px] text-[#5b646c]">2410 Ta&apos;zir + 2420 Purification</div>
              </div>

              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0f4c3a] bg-white p-4">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  PAR Allowance (GL 1310)
                </div>
                <div className="mt-1.5 text-right font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                  {fmt(parAging.glAllowance1310Minor, "USD")}
                </div>
                <div className="mt-1 font-mono text-[11px] text-[#5b646c] mizan-tabular">
                  Req: {fmt(parAging.totalRequiredProvisionMinor, "USD")}
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
                <div className="flex items-center justify-between border-b border-[#e9ecef] pb-3">
                  <div>
                    <h2 className="text-sm font-bold text-[#0f172a]">Financial &amp; Compliance Health</h2>
                    <p className="text-xs text-[#5b646c]">
                      Scope: {isAllScope ? "ALL OFFICES" : officeScope} · Business Date {initialData.businessDate}
                    </p>
                  </div>
                  <div className="flex items-center gap-1.5">
                    <AssetUnitBadge assetCode="USD" />
                    <AssetUnitBadge assetCode="GOLD_G" />
                    <AssetUnitBadge assetCode="SPEC_UNIT" />
                  </div>
                </div>
                <div className="mt-4 space-y-2.5 text-xs">
                  {[
                    {
                      label: "Trial Balance (All Assets)",
                      status: trialBalance.allAssetsBalanced ? "BALANCED" : "VARIANCE",
                      value: trialBalance.allAssetsBalanced ? "Zero Variance" : "Variance Detected",
                    },
                    {
                      label: "Sharia Balance Sheet (PSAK 401)",
                      status: balanceSheet.balanced ? "BALANCED" : "VARIANCE",
                      value: `Balance Diff: ${fmt(balanceSheet.balanceSheetDeltaMinor, "USD")}`,
                    },
                    {
                      label: "Charity Segregation (2410 / 2420)",
                      status: incomeStatement.charityExcludedVerified ? "VERIFIED" : "VARIANCE",
                      value: incomeStatement.charityExcludedVerified ? "Excluded from Revenue" : "Check Mapping",
                    },
                    {
                      label: "PAR Allowance Reconciliation",
                      status: parAging.allowanceReconciled ? "MATCHED" : "VARIANCE",
                      value: `${fmt(parAging.glAllowance1310Minor, "USD")} vs ${fmt(parAging.totalRequiredProvisionMinor, "USD")}`,
                    },
                    {
                      label: "16-Row Subledger Reconciliation",
                      status: reconciliation.allPassed ? "PASS" : "FAIL",
                      value: `${reconciliation.passedCount}/${reconciliation.totalCount} Checks Passed`,
                    },
                  ].map((item) => (
                    <div
                      key={item.label}
                      className="flex items-center justify-between gap-3 rounded-md border border-[#e9ecef] bg-[#f8f9fa] px-3.5 py-2.5"
                    >
                      <span className="font-medium text-[#212529]">{item.label}</span>
                      <div className="flex items-center gap-2">
                        <span className="font-mono text-[11px] text-[#495057] mizan-tabular">{item.value}</span>
                        <StatusBadge status={item.status} />
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
                <div className="border-b border-[#e9ecef] pb-3">
                  <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                  <p className="text-xs text-[#5b646c]">Open any financial report or run the live test suite</p>
                </div>
                <div className="mt-3 space-y-2">
                  {[
                    { tab: "reconciliation" as ReportTab, title: "16-Row Reconciliation", desc: "GL vs subledger proof matrix", icon: ClipboardCheck },
                    { tab: "trial_balance" as ReportTab, title: "Trial Balance", desc: "Multi-asset debit/credit proof", icon: Scale },
                    { tab: "balance_sheet" as ReportTab, title: "Sharia Balance Sheet", desc: "Assets, Wadiah, DST & Equity", icon: FileSpreadsheet },
                    { tab: "income_statement" as ReportTab, title: "Income & Charity", desc: "4000−5000 surplus & 2410/2420 funds", icon: TrendingUp },
                    { tab: "par_aging" as ReportTab, title: "PAR Aging & PPKA", desc: "OJK Kol 1–5 DPD provision schedule", icon: ShieldCheck },
                    { tab: "golden_vectors" as ReportTab, title: "58 Golden Vectors", desc: "Deterministic invariant test suite", icon: FlaskConical },
                  ].map((action) => {
                    const Icon = action.icon;
                    return (
                      <button
                        key={action.tab}
                        type="button"
                        onClick={() => setActiveTab(action.tab)}
                        className="group flex w-full items-center justify-between gap-3 rounded-lg border border-[#dee2e6] bg-[#f8f9fa] px-3.5 py-2 text-left transition-colors hover:border-[#0f4c3a]/40 hover:bg-[#e6f4f1]/60"
                      >
                        <div className="flex min-w-0 items-center gap-3">
                          <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-[#dee2e6] bg-white text-[#0f4c3a]">
                            <Icon className="h-3.5 w-3.5" aria-hidden="true" />
                          </span>
                          <div className="min-w-0">
                            <div className="truncate text-xs font-bold text-[#0f172a]">{action.title}</div>
                            <div className="truncate text-[11px] text-[#5b646c]">{action.desc}</div>
                          </div>
                        </div>
                        <ArrowRight className="h-3.5 w-3.5 shrink-0 text-[#868e96] group-hover:text-[#0f4c3a]" />
                      </button>
                    );
                  })}
                </div>
              </div>
            </div>
          </div>
        )}

        {/* 16-Row Reconciliation Tab */}
        {activeTab === "reconciliation" && (
          <div className="space-y-5">
            <div className="overflow-auto rounded-md border border-[#dee2e6] bg-white">
              <table className="w-full text-left text-xs">
                <thead className="sticky top-0 z-10 h-[40px] border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-3">#</th>
                    <th className="px-3">Check</th>
                    <th className="px-3">GL</th>
                    <th className="px-3">Asset</th>
                    <th className="px-3 text-right">GL Balance</th>
                    <th className="px-3 text-right">Sub-Ledger</th>
                    <th className="px-3 text-right">Variance</th>
                    <th className="px-3">Status</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {reconciliation.rows.map((row) => {
                    const isGold = row.assetCode === "GOLD_G";
                    return (
                      <tr
                        key={row.checkCode}
                        className={`h-[40px] transition-colors hover:bg-[#f8f9fa] ${
                          isGold ? "bg-[rgba(180,130,44,0.06)]" : ""
                        }`}
                      >
                        <td className="px-3 font-mono text-[#334155] mizan-tabular">
                          {row.rowNumber}
                        </td>
                        <td className="px-3 py-1.5">
                          <div className="font-medium text-[#0f172a]">
                            {row.label}
                          </div>
                          <div className="font-mono text-[10px] text-[#334155]">
                            {row.checkCode}
                            {row.note ? ` · ${row.note}` : ""}
                          </div>
                        </td>
                        <td className="px-3 font-mono text-[#334155]">
                          {row.glCode}
                        </td>
                        <td className="px-3">
                          <AssetUnitBadge assetCode={row.assetCode} />
                        </td>
                        <td
                          className={`px-3 text-right font-mono mizan-tabular ${
                            isGold ? "font-semibold text-[#8a5a00]" : "text-[#0f172a]"
                          }`}
                        >
                          {fmt(row.glBalanceMinor, row.assetCode)}
                        </td>
                        <td
                          className={`px-3 text-right font-mono mizan-tabular ${
                            isGold ? "font-semibold text-[#8a5a00]" : "text-[#0f172a]"
                          }`}
                        >
                          {fmt(row.subledgerTotalMinor, row.assetCode)}
                        </td>
                        <td
                          className={`px-3 text-right font-mono font-semibold mizan-tabular ${
                            row.varianceMinor === "0"
                              ? "text-[#008818]"
                              : "text-[#d23f3a]"
                          }`}
                        >
                          {fmt(row.varianceMinor, row.assetCode)}
                        </td>
                        <td className="px-3">
                          <StatusBadge status={row.passed ? "PASS" : "FAIL"} />
                        </td>
                      </tr>
                    );
                  })}
                  {/* Supplemental 1310 Loss Allowance row */}
                  <tr className="h-[40px] bg-[#f8f9fa]">
                    <td className="px-3 font-mono text-[#334155]">+</td>
                    <td className="px-3 py-1.5">
                      <div className="font-medium text-[#0f172a]">
                        {reconciliation.lossAllowanceSubledgerCheck.label}
                      </div>
                      <div className="font-mono text-[10px] text-[#334155]">
                        {reconciliation.lossAllowanceSubledgerCheck.checkCode} &middot;
                        Contra-Asset
                      </div>
                    </td>
                    <td className="px-3 font-mono text-[#334155]">1310</td>
                    <td className="px-3">
                      <AssetUnitBadge assetCode="USD" />
                    </td>
                    <td className="px-3 text-right font-mono text-[#0f172a] mizan-tabular">
                      {fmt(
                        reconciliation.lossAllowanceSubledgerCheck.glBalanceMinor,
                        "USD"
                      )}
                    </td>
                    <td className="px-3 text-right font-mono text-[#0f172a] mizan-tabular">
                      {fmt(
                        reconciliation.lossAllowanceSubledgerCheck
                          .subledgerTotalMinor,
                        "USD"
                      )}
                    </td>
                    <td className="px-3 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                      {fmt(
                        reconciliation.lossAllowanceSubledgerCheck.varianceMinor,
                        "USD"
                      )}
                    </td>
                    <td className="px-3">
                      <StatusBadge
                        status={
                          reconciliation.lossAllowanceSubledgerCheck.passed
                            ? "PASS"
                            : "FAIL"
                        }
                      />
                    </td>
                  </tr>
                </tbody>
                <tfoot className="sticky bottom-0 z-10 h-[37.5px] border-t border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold">
                  <tr className="h-[37.5px]">
                    <td colSpan={4} className="px-3 text-[#334155]">
                      ASSET-SEGREGATED RECONCILIATION SUMMARY
                    </td>
                    <td colSpan={3} className="px-3 text-right">
                      <div className="inline-flex flex-wrap items-center justify-end gap-2 font-mono mizan-tabular">
                        <span className="rounded bg-[rgba(180,130,44,0.14)] px-2 py-0.5 text-[#8a5a00]">
                          GOLD_G &Delta;{" "}
                          {fmt(
                            reconciliation.goldReserveDetail.exactClosureDeltaMinor,
                            "GOLD_G"
                          )}
                        </span>
                        <span className="rounded bg-[rgba(10,92,86,0.10)] px-2 py-0.5 text-[#0a5c56]">
                          SPEC_UNIT &Delta;{" "}
                          {fmt(
                            reconciliation.salamSpecMemoCheck.varianceMinor,
                            "SPEC_UNIT"
                          )}
                        </span>
                        <span className="rounded bg-[#e7ebed] px-2 py-0.5 text-[#0f172a]">
                          USD 1910{" "}
                          {fmt(reconciliation.bridgeMultiAssetCheck.usdMinor, "USD")}
                        </span>
                      </div>
                    </td>
                    <td className="px-3">
                      <StatusBadge
                        status={reconciliation.allPassed ? "PASS" : "FAIL"}
                      />
                    </td>
                  </tr>
                </tfoot>
              </table>
            </div>

            <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
              <div className="space-y-1.5 rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#8a5a00] bg-white p-4 text-xs">
                <div className="flex items-center justify-between">
                  <span className="font-semibold text-[#0f172a]">
                    Gold Reserve Coverage
                  </span>
                  <AssetUnitBadge assetCode="GOLD_G" />
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Vault Bullion (1110)</span>
                  <span className="font-mono font-semibold text-[#8a5a00] mizan-tabular">
                    {fmt(reconciliation.goldReserveDetail.vaultGoldMinor, "GOLD_G")}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Custody Liab (2120)</span>
                  <span className="font-mono text-[#8a5a00] mizan-tabular">
                    {fmt(
                      reconciliation.goldReserveDetail.custodyGoldMinor,
                      "GOLD_G"
                    )}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Hold Escrow (2130)</span>
                  <span className="font-mono text-[#8a5a00] mizan-tabular">
                    {fmt(
                      reconciliation.goldReserveDetail.holdEscrowGoldMinor,
                      "GOLD_G"
                    )}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Opening Contra (1930 CR)</span>
                  <span className="font-mono text-[#8a5a00] mizan-tabular">
                    {fmt(
                      reconciliation.goldReserveDetail.openingContraGoldMinor,
                      "GOLD_G"
                    )}
                  </span>
                </div>
                <div className="flex justify-between rounded bg-[rgba(180,130,44,0.14)] px-2 py-1 font-semibold">
                  <span className="text-[#8a5a00]">Closure Delta</span>
                  <span
                    className={`font-mono mizan-tabular ${
                      reconciliation.goldReserveDetail.coverageOk
                        ? "text-[#8a5a00]"
                        : "text-[#d23f3a]"
                    }`}
                  >
                    {fmt(
                      reconciliation.goldReserveDetail.exactClosureDeltaMinor,
                      "GOLD_G"
                    )}
                  </span>
                </div>
              </div>

              <div className="space-y-1.5 rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0a5c56] bg-white p-4 text-xs">
                <div className="flex items-center justify-between">
                  <span className="font-semibold text-[#0f172a]">
                    Salam Spec Memo Closure
                  </span>
                  <AssetUnitBadge assetCode="SPEC_UNIT" />
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Spec Control (1225 DR)</span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(
                      reconciliation.salamSpecMemoCheck.glSpecControl1225Minor,
                      "SPEC_UNIT"
                    )}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Spec Memo (9210 CR)</span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(
                      reconciliation.salamSpecMemoCheck.glSpecMemo9210Minor,
                      "SPEC_UNIT"
                    )}
                  </span>
                </div>
                <div className="flex justify-between border-t border-[#dee2e6] pt-1.5 font-semibold">
                  <span className="text-[#334155]">Variance</span>
                  <span
                    className={`font-mono mizan-tabular ${
                      reconciliation.salamSpecMemoCheck.passed
                        ? "text-[#008818]"
                        : "text-[#d23f3a]"
                    }`}
                  >
                    {fmt(
                      reconciliation.salamSpecMemoCheck.varianceMinor,
                      "SPEC_UNIT"
                    )}
                  </span>
                </div>
              </div>

              <div className="space-y-1.5 rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0f4c3a] bg-white p-4 text-xs">
                <div className="font-semibold text-[#0f172a]">
                  Multi-Asset Bridge Zero Check (1910)
                </div>
                <div className="flex items-center justify-between">
                  <AssetUnitBadge assetCode="USD" />
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(reconciliation.bridgeMultiAssetCheck.usdMinor, "USD")}
                  </span>
                </div>
                <div className="flex items-center justify-between">
                  <AssetUnitBadge assetCode="GOLD_G" />
                  <span className="font-mono font-semibold mizan-tabular text-[#8a5a00]">
                    {fmt(
                      reconciliation.bridgeMultiAssetCheck.goldMinor,
                      "GOLD_G"
                    )}
                  </span>
                </div>
                <div className="flex items-center justify-between">
                  <AssetUnitBadge assetCode="SPEC_UNIT" />
                  <span className="font-mono mizan-tabular text-[#0a5c56]">
                    {fmt(
                      reconciliation.bridgeMultiAssetCheck.specMinor,
                      "SPEC_UNIT"
                    )}
                  </span>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* Trial Balance Tab */}
        {activeTab === "trial_balance" && selectedTbSection && (
          <div className="space-y-4">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div className="inline-flex rounded-md border border-[#ced4da] bg-[#f8f9fa] p-0.5">
                {(["USD", "GOLD_G", "SPEC_UNIT"] as AssetCode[]).map((asset) => {
                  const active = tbAsset === asset;
                  return (
                    <button
                      key={asset}
                      type="button"
                      onClick={() => setTbAsset(asset)}
                      className={`rounded px-3 py-1.5 text-xs font-semibold transition-colors ${
                        active
                          ? asset === "GOLD_G"
                            ? "bg-[rgba(180,130,44,0.14)] text-[#8a5a00] shadow-sm"
                            : "bg-white text-[#0f4c3a] shadow-sm"
                          : "text-[#334155] hover:text-[#0f172a]"
                      }`}
                    >
                      {asset}
                    </button>
                  );
                })}
              </div>
              <div className="flex items-center gap-2 font-mono text-xs text-[#334155] mizan-tabular">
                <AssetUnitBadge assetCode={tbAsset} />
                <span>
                  DR {fmt(selectedTbSection.totalDetailDebitsMinor, tbAsset)} | CR{" "}
                  {fmt(selectedTbSection.totalDetailCreditsMinor, tbAsset)} | &Delta;{" "}
                  <span
                    className={
                      selectedTbSection.balanced
                        ? "font-semibold text-[#008818]"
                        : "font-semibold text-[#d23f3a]"
                    }
                  >
                    {fmt(selectedTbSection.deltaMinor, tbAsset)}
                  </span>
                </span>
              </div>
            </div>

            <div className="max-h-[600px] overflow-auto rounded-md border border-[#dee2e6] bg-white">
              <table className="w-full text-left text-xs">
                <thead className="sticky top-0 z-10 h-[40px] border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-3">GL Code</th>
                    <th className="px-3">Account</th>
                    <th className="px-3">Type</th>
                    <th className="px-3 text-right">Debit</th>
                    <th className="px-3 text-right">Credit</th>
                    <th className="px-3 text-right">Net Balance</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {tbFlatRows.map(({ node, depth }) => (
                    <tr
                      key={node.glCode}
                      className={`h-[40px] hover:bg-[#f8f9fa] ${
                        node.usage === "HEADER"
                          ? "bg-[#f8f9fa]/80 font-semibold"
                          : ""
                      }`}
                    >
                      <td className="px-3 font-mono text-[#334155]">
                        {node.glCode}
                      </td>
                      <td
                        className="px-3 text-[#0f172a]"
                        style={{ paddingLeft: `${12 + depth * 16}px` }}
                      >
                        {node.name}
                        {node.isContraAsset && (
                          <span className="ml-2 rounded border border-[#f59e0b]/30 bg-[rgba(245,158,11,0.14)] px-1.5 py-0.5 text-[10px] font-semibold text-[#9a6b01]">
                            CONTRA
                          </span>
                        )}
                      </td>
                      <td className="px-3 font-mono text-[10px] text-[#334155]">
                        {node.usage} &middot; {node.normalSide}
                      </td>
                      <td className="px-3 text-right font-mono mizan-tabular">
                        {fmt(node.debitTotalMinor, tbAsset)}
                      </td>
                      <td className="px-3 text-right font-mono mizan-tabular">
                        {fmt(node.creditTotalMinor, tbAsset)}
                      </td>
                      <td className="px-3 text-right font-mono font-medium mizan-tabular">
                        {fmt(node.netBalanceMinor, tbAsset)}
                      </td>
                    </tr>
                  ))}
                </tbody>
                <tfoot
                  className={`sticky bottom-0 z-10 h-[37.5px] border-t border-[#dee2e6] font-semibold ${assetFooterTone(
                    tbAsset
                  )}`}
                >
                  <tr className="h-[37.5px]">
                    <td colSpan={3} className="px-3 text-[11px] uppercase tracking-wide">
                      TOTAL ({tbAsset}) &middot; SEGREGATED LEDGER
                    </td>
                    <td className="px-3 text-right font-mono mizan-tabular">
                      {fmt(selectedTbSection.totalDetailDebitsMinor, tbAsset)}
                    </td>
                    <td className="px-3 text-right font-mono mizan-tabular">
                      {fmt(selectedTbSection.totalDetailCreditsMinor, tbAsset)}
                    </td>
                    <td className="px-3 text-right font-mono mizan-tabular">
                      &Delta; {fmt(selectedTbSection.deltaMinor, tbAsset)}
                    </td>
                  </tr>
                </tfoot>
              </table>
            </div>
          </div>
        )}

        {/* Sharia Balance Sheet Tab */}
        {activeTab === "balance_sheet" && (
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
            <div className="overflow-hidden rounded-md border border-[#dee2e6] bg-white">
              <div className="border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Assets (USD)
                </h2>
              </div>
              <div className="space-y-3 p-5 text-xs">
                <div className="flex justify-between">
                  <span className="text-[#334155]">Gross Assets</span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(balanceSheet.grossAssetsMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between text-[#9a6b01]">
                  <span>Less: Contra-Assets (1300/1310/1320)</span>
                  <span className="font-mono mizan-tabular">
                    ({fmt(balanceSheet.contraAssetsMinor, "USD")})
                  </span>
                </div>
                <div className="flex justify-between border-t border-[#dee2e6] pt-2.5 text-sm font-bold text-[#0f172a]">
                  <span>Net Assets (1000)</span>
                  <span className="font-mono mizan-tabular">
                    {fmt(balanceSheet.netAssetsMinor, "USD")}
                  </span>
                </div>

                <div className="mt-4 space-y-2 border-t border-[#dee2e6] pt-4">
                  <div className="flex items-center justify-between">
                    <span className="font-semibold text-[#0f172a]">
                      Asset-Segregated Custody Schedules
                    </span>
                    <AssetUnitBadge assetCode="GOLD_G" />
                  </div>
                  <div className="rounded border border-[rgba(180,130,44,0.35)] bg-[rgba(180,130,44,0.14)] p-3 space-y-1.5 text-[#8a5a00]">
                    <div className="flex justify-between">
                      <span>Gold Vault (1110)</span>
                      <span className="font-mono font-semibold mizan-tabular">
                        {fmt(
                          balanceSheet.multiAssetSchedule.goldVaultMinor,
                          "GOLD_G"
                        )}
                      </span>
                    </div>
                    <div className="flex justify-between">
                      <span>Gold Custody (2120)</span>
                      <span className="font-mono mizan-tabular">
                        {fmt(
                          balanceSheet.multiAssetSchedule.goldCustodyLiabMinor,
                          "GOLD_G"
                        )}
                      </span>
                    </div>
                    <div className="flex justify-between">
                      <span>Gold Holds (2130)</span>
                      <span className="font-mono mizan-tabular">
                        {fmt(
                          balanceSheet.multiAssetSchedule.goldHoldEscrowMinor,
                          "GOLD_G"
                        )}
                      </span>
                    </div>
                    <div className="flex justify-between border-t border-[rgba(180,130,44,0.3)] pt-1.5 font-semibold">
                      <span>Gold Exact Closure &Delta;</span>
                      <span className="font-mono mizan-tabular">
                        {fmt(
                          balanceSheet.multiAssetSchedule
                            .goldExactClosureDeltaMinor,
                          "GOLD_G"
                        )}
                      </span>
                    </div>
                  </div>

                  <div className="flex items-center justify-between pt-2">
                    <span className="text-[#334155]">
                      Salam Spec Control (1225)
                    </span>
                    <span className="font-mono font-medium text-[#0a5c56] mizan-tabular">
                      {fmt(
                        balanceSheet.multiAssetSchedule.salamSpecControlMinor,
                        "SPEC_UNIT"
                      )}
                    </span>
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-[#334155]">
                      Salam Spec Memo (9210)
                    </span>
                    <span className="font-mono font-medium text-[#0a5c56] mizan-tabular">
                      {fmt(
                        balanceSheet.multiAssetSchedule.salamSpecMemoMinor,
                        "SPEC_UNIT"
                      )}
                    </span>
                  </div>
                </div>
              </div>
            </div>

            <div className="overflow-hidden rounded-md border border-[#dee2e6] bg-white">
              <div className="border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5 flex items-center justify-between">
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Liabilities, DST &amp; Equity (USD)
                </h2>
                <StatusBadge
                  status={balanceSheet.balanced ? "BALANCED" : "VARIANCE"}
                />
              </div>
              <div className="space-y-3 p-5 text-xs">
                <div className="flex justify-between">
                  <span className="text-[#334155]">Total Liabilities (2000)</span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(balanceSheet.totalLiabilitiesMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between pl-4 text-[11px] text-[#334155]">
                  <span>incl. Charity Pool (2410 + 2420)</span>
                  <span className="font-mono mizan-tabular">
                    {fmt(balanceSheet.charityPoolLiabilityMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">
                    Temporary Syirkah Funds / DST (3100)
                  </span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(balanceSheet.tempSyirkahFundsMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Paid-In Equity (3200)</span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(balanceSheet.paidInEquityMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">
                    Current Period Surplus (4000 &minus; 5000)
                  </span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(balanceSheet.currentPeriodSurplusMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between border-t border-[#dee2e6] pt-2.5 text-sm font-bold text-[#0f172a]">
                  <span>Total Liabilities + DST + Equity</span>
                  <span className="font-mono mizan-tabular">
                    {fmt(balanceSheet.totalRightHandSideMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between pt-2 font-mono text-xs mizan-tabular">
                  <span className="text-[#334155]">Balance Sheet Delta</span>
                  <span
                    className={
                      balanceSheet.balanced
                        ? "font-semibold text-[#008818]"
                        : "font-semibold text-[#d23f3a]"
                    }
                  >
                    {fmt(balanceSheet.balanceSheetDeltaMinor, "USD")}
                  </span>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* Income Statement Tab */}
        {activeTab === "income_statement" && (
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
            <div className="overflow-hidden rounded-md border border-[#dee2e6] bg-white">
              <div className="flex items-center justify-between border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Operating Income &amp; Expenses (USD)
                </h2>
                <StatusBadge
                  status={
                    incomeStatement.charityExcludedVerified
                      ? "VERIFIED"
                      : "VARIANCE"
                  }
                  label={
                    incomeStatement.charityExcludedVerified
                      ? "2410/2420 EXCLUDED"
                      : "SHARIAH ALERT"
                  }
                />
              </div>
              <div className="space-y-3 p-5 text-xs">
                <div className="flex justify-between">
                  <span className="text-[#334155]">Operating Income (4000)</span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(incomeStatement.totalOperatingIncomeMinor, "USD")}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">Operating Expenses (5000)</span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    ({fmt(incomeStatement.totalOperatingExpenseMinor, "USD")})
                  </span>
                </div>
                <div className="flex justify-between border-t border-[#dee2e6] pt-2.5 text-sm font-bold text-[#0f172a]">
                  <span>Net Operating Surplus</span>
                  <span className="font-mono mizan-tabular">
                    {fmt(incomeStatement.netOperatingSurplusMinor, "USD")}
                  </span>
                </div>
              </div>
            </div>

            <div className="overflow-hidden rounded-md border border-[#dee2e6] bg-white">
              <div className="border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Standalone Charity Funds (Dana Kebajikan)
                </h2>
              </div>
              <div className="space-y-3 p-5 text-xs">
                <p className="text-[#334155]">
                  Segregated liability pools excluded from bank P&amp;L and
                  operating income.
                </p>
                <div className="flex justify-between">
                  <span className="text-[#334155]">
                    Ta&apos;zir Late-Payment Pool (2410)
                  </span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(
                      incomeStatement.charityFundsStatement.tazirPoolMinor,
                      "USD"
                    )}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#334155]">
                    Non-Halal Purification Pool (2420)
                  </span>
                  <span className="font-mono mizan-tabular text-[#0f172a]">
                    {fmt(
                      incomeStatement.charityFundsStatement
                        .purificationPoolMinor,
                      "USD"
                    )}
                  </span>
                </div>
                <div className="flex justify-between border-t border-[#dee2e6] pt-2.5 text-sm font-bold text-[#0f172a]">
                  <span>Total Charity Funds</span>
                  <span className="font-mono mizan-tabular">
                    {fmt(
                      incomeStatement.charityFundsStatement
                        .totalCharityFundsMinor,
                      "USD"
                    )}
                  </span>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* PAR Aging Tab */}
        {activeTab === "par_aging" && (
          <div className="space-y-4">
            <div className="overflow-auto rounded-md border border-[#dee2e6] bg-white">
              <table className="w-full text-left text-xs">
                <thead className="sticky top-0 z-10 h-[40px] border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-4">PAR Bucket</th>
                    <th className="px-4 text-right">PPKA Rate (%)</th>
                    <th className="px-4 text-right">Contracts</th>
                    <th className="px-4 text-right">Gross Principal</th>
                    <th className="px-4 text-right">Required Provision</th>
                    <th className="px-4 text-right">Booked Allowance</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {parAging.buckets.map((b) => (
                    <tr key={b.bucket} className="h-[40px] hover:bg-[#f8f9fa]">
                      <td className="px-4 font-mono font-semibold text-[#0f172a]">
                        {b.bucket}
                      </td>
                      <td className="px-4 text-right font-mono text-[#334155] mizan-tabular">
                        {(b.rateBps / 100).toFixed(0)}%
                      </td>
                      <td className="px-4 text-right font-mono text-[#0f172a] mizan-tabular">
                        {b.contractCount}
                      </td>
                      <td className="px-4 text-right font-mono text-[#0f172a] mizan-tabular">
                        {fmt(b.grossPrincipalMinor, "USD")}
                      </td>
                      <td className="px-4 text-right font-mono text-[#0f172a] mizan-tabular">
                        {fmt(b.requiredProvisionMinor, "USD")}
                      </td>
                      <td className="px-4 text-right font-mono text-[#0f172a] mizan-tabular">
                        {fmt(b.bookedAllowanceMinor, "USD")}
                      </td>
                    </tr>
                  ))}
                </tbody>
                <tfoot className="sticky bottom-0 z-10 h-[37.5px] border-t border-[#dee2e6] bg-[#f8f9fa] font-semibold text-[#0f172a]">
                  <tr className="h-[37.5px]">
                    <td className="px-4">TOTAL (USD)</td>
                    <td className="px-4" />
                    <td className="px-4 text-right font-mono mizan-tabular">
                      {parAging.totalActiveContracts}
                    </td>
                    <td className="px-4 text-right font-mono mizan-tabular">
                      {fmt(parAging.totalGrossPrincipalMinor, "USD")}
                    </td>
                    <td className="px-4 text-right font-mono mizan-tabular">
                      {fmt(parAging.totalRequiredProvisionMinor, "USD")}
                    </td>
                    <td className="px-4 text-right font-mono mizan-tabular">
                      {fmt(parAging.totalBookedSubledgerAllowanceMinor, "USD")}
                    </td>
                  </tr>
                </tfoot>
              </table>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 rounded-md border border-[#dee2e6] bg-white px-4 py-3 text-xs">
              <span className="text-[#334155]">
                Sub-Ledger Allowance vs GL(1310, USD):
              </span>
              <div className="flex items-center gap-3 font-mono mizan-tabular">
                <span className="text-[#0f172a]">
                  GL 1310: {fmt(parAging.glAllowance1310Minor, "USD")}
                </span>
                <span className="text-[#334155]">
                  Variance: {fmt(parAging.allowanceVarianceMinor, "USD")}
                </span>
                <StatusBadge
                  status={parAging.allowanceReconciled ? "MATCHED" : "VARIANCE"}
                  label={parAging.allowanceReconciled ? "RECONCILED" : "VARIANCE"}
                />
              </div>
            </div>
          </div>
        )}

        {/* Golden Vectors Tab */}
        {activeTab === "golden_vectors" && (
          <div className="space-y-4">
            <div className="flex flex-wrap items-center justify-between gap-3 rounded-md border border-[#dee2e6] bg-white px-4 py-3">
              <div className="space-y-0.5">
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Live Golden Test Vector Verification Runner
                </h2>
                <p className="text-xs text-[#334155]">
                  Executes 58 deterministic, non-mutating BigInt assertions against
                  live production exports via GET /api/health/golden-vectors.
                </p>
              </div>

              <div className="flex items-center gap-2">
                {goldenReport && (
                  <StatusBadge
                    status={goldenReport.ok ? "PASS" : "FAIL"}
                    label={`${goldenReport.passedVectors}/${goldenReport.totalVectors} ${goldenReport.status}`}
                  />
                )}
                <button
                  type="button"
                  disabled={goldenLoading}
                  onClick={handleRunGoldenVectors}
                  className="inline-flex h-[33px] items-center gap-1.5 rounded-md border border-[#ced4da] bg-white px-3 text-xs font-semibold text-[#0f4c3a] transition-colors hover:bg-[#e6f0ec] disabled:opacity-50"
                >
                  <RefreshCw
                    className={`h-3.5 w-3.5 ${goldenLoading ? "animate-spin" : ""}`}
                    aria-hidden="true"
                  />
                  {goldenReport ? "Re-run Suite" : "Run Suite"}
                </button>
              </div>
            </div>

            {goldenError && (
              <div className="rounded-md border border-[#d23f3a]/30 bg-[rgba(239,68,68,0.08)] px-4 py-3 text-xs text-[#d23f3a]">
                {goldenError}
              </div>
            )}

            {!goldenReport && !goldenLoading && !goldenError && (
              <div className="rounded-md border border-dashed border-[#ced4da] bg-white p-8 text-center">
                <FlaskConical className="mx-auto mb-2 h-6 w-6 text-[#0a5c56]" aria-hidden="true" />
                <p className="text-sm font-semibold text-[#0f172a]">
                  Run Live Compliance &amp; Ledger Verification
                </p>
                <p className="mt-1 text-xs text-[#334155]">
                  Click &ldquo;Run Live Golden Vectors&rdquo; above to execute all 58
                  read-only accounting &amp; Shariah checks without modifying branch data.
                </p>
              </div>
            )}

            {goldenReport && (
              <div className="max-h-[540px] overflow-auto rounded-md border border-[#dee2e6] bg-white">
                <table className="w-full text-left text-xs">
                  <thead className="sticky top-0 z-10 h-[40px] border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wide text-[#334155]">
                    <tr className="h-[40px]">
                      <th className="px-4">Vector ID</th>
                      <th className="px-4">Module</th>
                      <th className="px-4">Assertion</th>
                      <th className="px-4">Status</th>
                      <th className="px-4">Expected</th>
                      <th className="px-4">Actual</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#dee2e6]">
                    {goldenReport.vectors.map((vec) => (
                      <tr
                        key={vec.vectorId}
                        className={`h-[40px] ${
                          vec.passed
                            ? "hover:bg-[#f8f9fa]"
                            : "bg-[rgba(239,68,68,0.06)]"
                        }`}
                      >
                        <td className="whitespace-nowrap px-4 font-mono font-semibold text-[#0f172a]">
                          {vec.vectorId}
                        </td>
                        <td className="whitespace-nowrap px-4 text-[#334155]">
                          {vec.module}
                        </td>
                        <td className="px-4 py-1.5 text-[#0f172a]">
                          <div className="font-medium">{vec.name}</div>
                          <div className="text-[11px] text-[#334155]">
                            {vec.assertionDetail}
                          </div>
                        </td>
                        <td className="whitespace-nowrap px-4">
                          <StatusBadge status={vec.status} />
                        </td>
                        <td className="px-4 font-mono text-[11px] text-[#334155] mizan-tabular">
                          {vec.expected}
                        </td>
                        <td className="px-4 font-mono text-[11px] text-[#0f172a] mizan-tabular">
                          {vec.actual}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot className="sticky bottom-0 z-10 h-[37.5px] border-t border-[#dee2e6] bg-[#f8f9fa] font-semibold">
                    <tr className="h-[37.5px]">
                      <td colSpan={3} className="px-4 text-[11px] uppercase tracking-wide text-[#334155]">
                        TOTAL GOLDEN VECTORS ({goldenReport.totalVectors})
                      </td>
                      <td colSpan={3} className="px-4 text-right font-mono text-[11px] mizan-tabular">
                        <span className="text-[#008818]">
                          {goldenReport.passedVectors} PASS
                        </span>
                        {" · "}
                        <span
                          className={
                            goldenReport.failedVectors > 0
                              ? "text-[#d23f3a]"
                              : "text-[#334155]"
                          }
                        >
                          {goldenReport.failedVectors} FAIL
                        </span>
                      </td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
