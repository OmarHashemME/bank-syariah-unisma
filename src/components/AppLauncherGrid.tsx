"use client";

import type { ReactNode } from "react";
import { useMemo, useState } from "react";
import Link from "next/link";
import {
  AlertTriangle,
  ArrowUpRight,
  Building2,
  CheckCircle2,
  Clock,
  Landmark,
  RefreshCw,
  Scale,
  Search,
  ShieldCheck,
  UserCog,
  Vault,
} from "lucide-react";
import type { DynamicBadgeKey } from "@/lib/registry/app-registry";
import { IconResolver } from "./IconResolver";
import { useShellContext } from "./AppShell";
import { BssWelcomeFlow } from "./bss/BssWelcomeFlow";
import { useBssSession } from "./bss/BssSessionContext";
import { BSS_APPS } from "./bss/bss-directory";

export interface ExecutiveKpiSummary {
  readonly connected: boolean;
  readonly epochId: string;
  readonly businessDate: string;
  readonly netAssetsDisplay: string;
  readonly vaultUsdDisplay: string;
  readonly vaultGoldDisplay: string;
  readonly goldCoverageOk: boolean;
  readonly activeFinancingDisplay: string;
  readonly reconciliationPassed: number;
  readonly reconciliationTotal: number;
  readonly reconciliationAllPassed: boolean;
  readonly balanceSheetBalanced: boolean;
  readonly pendingApprovalsCount: number;
}

interface AppLauncherGridProps {
  badgeMap: Partial<Record<DynamicBadgeKey, number | string>>;
  executiveKpis?: ExecutiveKpiSummary;
  resetSeedSlot?: ReactNode;
}

const APP_ICON_GRADIENT: Readonly<Record<string, string>> = {
  murabaha: "bg-gradient-to-br from-[#0F4C3A] to-[#1A7A5E]",
  salam: "bg-gradient-to-br from-[#0F4C3A] to-[#1E6F5C]",
  deposits: "bg-gradient-to-br from-[#8F620F] to-[#C59B27]",
  pools: "bg-gradient-to-br from-[#9C6A12] to-[#C9962B]",
  accounting: "bg-gradient-to-br from-[#0B525B] to-[#14746F]",
  products: "bg-gradient-to-br from-[#0C5E67] to-[#18808A]",
  reports: "bg-gradient-to-br from-[#0A4E59] to-[#157A8C]",
  procurement: "bg-gradient-to-br from-[#2B3E50] to-[#435D75]",
  parties: "bg-gradient-to-br from-[#334155] to-[#52657A]",
  governance: "bg-gradient-to-br from-[#3A2E5C] to-[#5A4890]",
  dps: "bg-gradient-to-br from-[#2E3A59] to-[#495B8A]",
  risk: "bg-gradient-to-br from-[#8A2C2C] to-[#B83B3B]",
};

const SHORT_STANDARD_LABEL: Readonly<Record<string, string>> = {
  murabaha: "PSAK 402 · Fatwa 04/2000",
  salam: "PSAK 403 · Fatwa 05/2000",
  deposits: "Fatwa 166 & 167/2026",
  parties: "POJK 5/2016 · 4-Eyes",
  procurement: "Wakalah · Fatwa 10/2000",
  products: "PSAK 401–405 · ISAK 401",
  pools: "PSAK 405 · Fatwa 15/2000",
  accounting: "PSAK 401 (eks 101)",
  risk: "POJK 2/2022 · PSAK 413",
  governance: "SE BI 13/23 · POJK 2/2024",
  dps: "POJK 2/2024 · POJK 1/2019",
  reports: "OJK / PAPSI Ready",
};

export function AppLauncherGrid({
  badgeMap,
  executiveKpis,
  resetSeedSlot,
}: AppLauncherGridProps) {
  const { refreshHealthProbe, syncKernelPersona, health, snapshot } =
    useShellContext();
  const { state, activeRole, activeOffice, setStep } = useBssSession();
  const [searchQuery, setSearchQuery] = useState("");

  const filteredApps = useMemo(() => {
    const query = searchQuery.trim().toLowerCase();
    if (!query) return BSS_APPS;
    return BSS_APPS.filter(
      (app) =>
        app.name.toLowerCase().includes(query) ||
        app.subtitle.toLowerCase().includes(query) ||
        app.standardTag.toLowerCase().includes(query)
    );
  }, [searchQuery]);

  const reconStatus = badgeMap.RECONCILIATION_HEALTH
    ? String(badgeMap.RECONCILIATION_HEALTH)
    : undefined;
  const pendingApprovalsCount =
    typeof badgeMap.PENDING_APPROVALS_COUNT === "number"
      ? badgeMap.PENDING_APPROVALS_COUNT
      : snapshot.pendingApprovalCount;

  const isReconHealthy =
    executiveKpis?.reconciliationAllPassed ||
    (reconStatus?.toUpperCase().includes("ZERO VARIANCE") ?? false);

  return (
    <BssWelcomeFlow onKernelSync={syncKernelPersona}>
      <div className="mx-auto w-full max-w-[1040px] space-y-5 py-3">
        {/* Sovereign Emerald Executive Hero Cockpit (BSM / Odoo 19 Aesthetic) */}
        <section
          aria-label="Executive Branch Cockpit"
          className="relative overflow-hidden rounded-2xl border border-[#0A382A] border-t-[3px] border-t-[#C59B27] bg-gradient-to-br from-[#082E23] via-[#0F4C3A] to-[#135C48] p-5 text-white shadow-sm sm:p-6"
        >
          {/* Subtle architectural geometric highlight */}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute -right-16 -top-16 h-56 w-56 rounded-full bg-[#C59B27]/10 blur-3xl"
          />

          <div className="relative flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
            <div className="min-w-0 space-y-1.5">
              <div className="flex flex-wrap items-center gap-2">
                <span className="inline-flex items-center gap-1.5 rounded-full border border-[#C59B27]/45 bg-[#C59B27]/15 px-2.5 py-0.5 text-[10.5px] font-semibold uppercase tracking-wider text-[#F4DDA0]">
                  {activeOffice.bwmpTier} · {activeOffice.code}
                </span>
                <span className="inline-flex items-center gap-1 rounded-full border border-white/20 bg-white/10 px-2.5 py-0.5 text-[10.5px] font-medium text-[#D1FAE5]">
                  {activeRole.lineOfDefense}
                </span>
                <span className="font-mono text-[10.5px] text-white/75 mizan-tabular">
                  {executiveKpis?.businessDate ?? snapshot.businessDate}
                </span>
              </div>

              <h1 className="font-display text-xl font-bold tracking-tight text-white sm:text-[22px]">
                Welcome, {state.fullName || "BSS Participant"}
              </h1>

              <p className="flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-white/80">
                <span className="inline-flex items-center gap-1.5 font-medium text-white">
                  <Building2 className="h-3.5 w-3.5 text-[#A7F3D0]" aria-hidden="true" />
                  {activeOffice.name}
                </span>
                <span className="text-white/40">·</span>
                <span className="text-[#D1FAE5]">{activeRole.indonesianTitle}</span>
                <span className="text-white/40">·</span>
                <span className="font-mono text-white/90">
                  {activeOffice.defaultBwmpLimit}
                </span>
              </p>
            </div>

            <div className="flex shrink-0 items-center gap-2">
              <button
                type="button"
                onClick={() => setStep("roles")}
                className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-white/25 bg-white/10 px-3.5 text-xs font-semibold text-white backdrop-blur-xs transition-colors hover:bg-white/20 whitespace-nowrap"
              >
                <UserCog className="h-3.5 w-3.5 text-[#F4DDA0]" aria-hidden="true" />
                <span>Switch Role / Branch</span>
              </button>
            </div>
          </div>

          {/* 4-Card Live Branch KPI Strip */}
          <div className="relative mt-5 grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <Link
              href="/apps/ledger"
              className="group rounded-xl border border-white/15 bg-white/[0.08] p-3.5 backdrop-blur-xs transition-colors hover:border-[#A7F3D0]/50 hover:bg-white/[0.13]"
            >
              <div className="flex items-center justify-between text-[11px] font-medium text-[#D1FAE5]">
                <span>Total Net Assets</span>
                <Landmark className="h-3.5 w-3.5 text-[#A7F3D0]" aria-hidden="true" />
              </div>
              <div className="mt-1.5 font-mono text-lg font-bold tracking-tight text-white mizan-tabular">
                {executiveKpis?.netAssetsDisplay ?? "—"}
              </div>
              <div className="mt-1 flex items-center justify-between text-[10.5px] text-white/70">
                <span>
                  {executiveKpis?.balanceSheetBalanced
                    ? "PSAK 401 Balanced (Δ $0.00)"
                    : "Active GL Portfolio"}
                </span>
                <ArrowUpRight className="h-3 w-3 opacity-60 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" aria-hidden="true" />
              </div>
            </Link>

            <Link
              href="/apps/deposits"
              className="group rounded-xl border border-[#C59B27]/35 bg-[#C59B27]/[0.12] p-3.5 backdrop-blur-xs transition-colors hover:border-[#F4DDA0]/60 hover:bg-[#C59B27]/[0.18]"
            >
              <div className="flex items-center justify-between text-[11px] font-medium text-[#F4DDA0]">
                <span>Khazanah Gold 1:1</span>
                <Vault className="h-3.5 w-3.5 text-[#F4DDA0]" aria-hidden="true" />
              </div>
              <div className="mt-1.5 font-mono text-lg font-bold tracking-tight text-white mizan-tabular">
                {executiveKpis?.vaultGoldDisplay ?? "—"}
              </div>
              <div className="mt-1 flex items-center justify-between text-[10.5px] text-[#F4DDA0]/90">
                <span className="truncate font-mono">
                  {executiveKpis?.goldCoverageOk
                    ? "EXACT 1:1 COVERED"
                    : "Fatwa 166 & 167/2026"}
                </span>
                <ArrowUpRight className="h-3 w-3 shrink-0 opacity-70 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" aria-hidden="true" />
              </div>
            </Link>

            <Link
              href="/apps/governance?tab=QUEUE"
              className={`group rounded-xl border p-3.5 backdrop-blur-xs transition-colors ${
                pendingApprovalsCount > 0
                  ? "border-[#FCA5A5]/45 bg-[#CB2F2F]/25 hover:bg-[#CB2F2F]/35"
                  : "border-white/15 bg-white/[0.08] hover:border-[#A7F3D0]/50 hover:bg-white/[0.13]"
              }`}
            >
              <div className="flex items-center justify-between text-[11px] font-medium text-white/90">
                <span>Komite 4-Eyes Queue</span>
                <Clock className="h-3.5 w-3.5 text-[#F4DDA0]" aria-hidden="true" />
              </div>
              <div className="mt-1.5 flex items-baseline gap-2">
                <span className="font-mono text-lg font-bold tracking-tight text-white mizan-tabular">
                  {pendingApprovalsCount}
                </span>
                <span className="text-xs font-medium text-white/80">
                  {pendingApprovalsCount === 1 ? "awaiting approval" : "pending items"}
                </span>
              </div>
              <div className="mt-1 flex items-center justify-between text-[10.5px] text-white/75">
                <span>
                  {pendingApprovalsCount > 0
                    ? "Action required · Click to review"
                    : "All commands cleared"}
                </span>
                <ArrowUpRight className="h-3 w-3 opacity-60 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" aria-hidden="true" />
              </div>
            </Link>

            <Link
              href="/apps/reports"
              className="group rounded-xl border border-white/15 bg-white/[0.08] p-3.5 backdrop-blur-xs transition-colors hover:border-[#A7F3D0]/50 hover:bg-white/[0.13]"
            >
              <div className="flex items-center justify-between text-[11px] font-medium text-[#D1FAE5]">
                <span>Ledger &amp; Sharia Audit</span>
                <ShieldCheck className="h-3.5 w-3.5 text-[#A7F3D0]" aria-hidden="true" />
              </div>
              <div className="mt-1.5 font-mono text-lg font-bold tracking-tight text-white mizan-tabular">
                {executiveKpis?.connected
                  ? `${executiveKpis.reconciliationPassed}/${executiveKpis.reconciliationTotal}`
                  : "58/58"}
              </div>
              <div className="mt-1 flex items-center justify-between text-[10.5px] text-[#A7F3D0]">
                <span>
                  {isReconHealthy
                    ? "Zero Variance · 58/58 Pass"
                    : "58 Shariah & Ledger Checks"}
                </span>
                <ArrowUpRight className="h-3 w-3 opacity-60 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" aria-hidden="true" />
              </div>
            </Link>
          </div>
        </section>

        {/* Executive Quick-Workflow Strip (Tailored for Branch Manager Demo) */}
        <div className="flex flex-wrap items-center justify-between gap-2.5">
          <div className="flex flex-wrap items-center gap-2">
            <span className="text-[11px] font-semibold uppercase tracking-wider text-[#5B646C]">
              Quick Flows:
            </span>
            <Link
              href="/apps/governance?tab=QUEUE"
              className="inline-flex h-8 items-center gap-1.5 rounded-full border border-[#DEE2E6] bg-white px-3 text-xs font-medium text-[#212529] transition-colors hover:border-[#0F4C3A] hover:bg-[#E6F4F1] hover:text-[#0F4C3A]"
            >
              <CheckCircle2 className="h-3.5 w-3.5 text-[#0F4C3A]" aria-hidden="true" />
              <span>Komite 4-Eyes Approval</span>
            </Link>
            <Link
              href="/apps/murabaha"
              className="inline-flex h-8 items-center gap-1.5 rounded-full border border-[#DEE2E6] bg-white px-3 text-xs font-medium text-[#212529] transition-colors hover:border-[#0F4C3A] hover:bg-[#E6F4F1] hover:text-[#0F4C3A]"
            >
              <Scale className="h-3.5 w-3.5 text-[#0F4C3A]" aria-hidden="true" />
              <span>Murabaha PSAK 402</span>
            </Link>
            <Link
              href="/apps/reports?tab=reconciliation"
              className="inline-flex h-8 items-center gap-1.5 rounded-full border border-[#DEE2E6] bg-white px-3 text-xs font-medium text-[#212529] transition-colors hover:border-[#8A5A00] hover:bg-[#FAF4E6] hover:text-[#6B4500]"
            >
              <Vault className="h-3.5 w-3.5 text-[#8A5A00]" aria-hidden="true" />
              <span>16-Row Reconciliation</span>
            </Link>
          </div>

          <div className="relative w-full sm:w-64">
            <Search
              className="pointer-events-none absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-[#5B646C]"
              aria-hidden="true"
            />
            <label htmlFor="launcher-search" className="sr-only">
              Filter applications
            </label>
            <input
              id="launcher-search"
              type="search"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Filter apps or Ctrl+K..."
              className="h-8 w-full rounded-full border border-[#CED4DA] bg-white pl-8 pr-3 text-xs text-[#212529] placeholder:text-[#5B646C] outline-none transition-colors focus:border-[#0F4C3A] focus:ring-2 focus:ring-[#0F4C3A]/15"
            />
          </div>
        </div>

        {/* Firestore Connectivity Warning (only shown on error) */}
        {health.status === "error" && (
          <section
            role="status"
            aria-label="Firestore connectivity notice"
            className="rounded-lg border border-[#8A5A00]/30 bg-[#FAF4E6] p-4 text-[#6B4500]"
          >
            <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
              <div className="flex items-start gap-3">
                <AlertTriangle
                  className="mt-0.5 h-4 w-4 shrink-0 text-[#8A5A00]"
                  aria-hidden="true"
                />
                <div className="space-y-1 text-xs">
                  <div className="font-semibold">
                    Database connection check returned{" "}
                    <span className="font-mono">{health.errorCode}</span>
                  </div>
                  <p className="leading-relaxed">{health.message}</p>
                  <p className="leading-relaxed opacity-85">
                    {health.remediation}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => void refreshHealthProbe()}
                className="inline-flex items-center gap-1.5 self-start rounded-md border border-[#8A5A00]/35 bg-white px-3 py-1.5 text-xs font-medium text-[#6B4500] hover:bg-[#F1F3F5] whitespace-nowrap shrink-0"
              >
                <RefreshCw className="h-3.5 w-3.5" aria-hidden="true" />
                Retry Probe
              </button>
            </div>
          </section>
        )}

        {/* Executive Odoo 19 12-App Grid (Domain-Coded Icons, Zero Truncated Footers) */}
        {filteredApps.length === 0 ? (
          <div className="rounded-xl border border-[#DEE2E6] bg-white px-6 py-12 text-center">
            <p className="text-sm font-semibold text-black">
              No matching applications found
            </p>
            <p className="mt-1 text-xs text-[#5B646C]">
              Try another keyword or press Ctrl+K to search all commands.
            </p>
            <button
              type="button"
              onClick={() => setSearchQuery("")}
              className="mt-4 rounded-md border border-[#CED4DA] bg-white px-3.5 py-1.5 text-xs font-medium text-[#212529] hover:bg-[#F1F3F5]"
            >
              Clear Filter
            </button>
          </div>
        ) : (
          <nav
            aria-label="BSS Application Launcher"
            className="grid grid-cols-1 gap-3.5 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4"
          >
            {filteredApps.map((app) => {
              const isFocus = activeRole.focusAppIds.includes(app.id);
              const badgeLabel =
                app.id === "governance" && pendingApprovalsCount > 0
                  ? `${pendingApprovalsCount} Pending`
                  : app.id === "reports" && reconStatus
                    ? reconStatus.toUpperCase().includes("ZERO VARIANCE")
                      ? "0 Variance"
                      : reconStatus
                    : app.badge;

              const badgeToneClass =
                app.id === "governance" && pendingApprovalsCount > 0
                  ? "border-[#CB2F2F]/30 bg-[#CB2F2F]/10 text-[#B42318]"
                  : app.badgeTone === "gold"
                    ? "border-[#C59B27]/40 bg-[#FAF4E6] text-[#6B4500]"
                    : app.badgeTone === "red"
                      ? "border-[#CB2F2F]/25 bg-[#FEF2F2] text-[#B42318]"
                      : "border-[#B2DFDB] bg-[#E6F4F1] text-[#0A5C56]";

              const iconGradient =
                APP_ICON_GRADIENT[app.id] ??
                "bg-gradient-to-br from-[#0F4C3A] to-[#1A7A5E]";
              const cleanFooter = SHORT_STANDARD_LABEL[app.id] ?? app.standardTag;

              return (
                <Link
                  key={app.id}
                  href={app.href}
                  title={app.subtitle}
                  className={`group flex flex-col justify-between rounded-xl border bg-white p-4 transition-all duration-150 hover:-translate-y-0.5 hover:border-[#0F4C3A]/60 hover:shadow-md focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0F4C3A] ${
                    isFocus
                      ? "border-[#0F4C3A]/35 shadow-[0_1px_2px_rgba(15,76,58,0.06)]"
                      : "border-[#E5E7EB]"
                  }`}
                >
                  <div>
                    <div className="flex items-start justify-between gap-2">
                      <div
                        className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-xl text-white shadow-xs transition-transform duration-150 group-hover:scale-105 ${iconGradient}`}
                      >
                        <IconResolver name={app.iconKey} className="h-5 w-5" />
                      </div>
                      {badgeLabel && (
                        <span
                          className={`rounded-full border px-2 py-0.5 font-mono text-[10px] font-semibold whitespace-nowrap mizan-tabular ${badgeToneClass}`}
                        >
                          {badgeLabel}
                        </span>
                      )}
                    </div>

                    <div className="mt-3.5 text-[14px] font-semibold tracking-tight text-[#0F172A] group-hover:text-[#0F4C3A]">
                      {app.name}
                    </div>
                    <p className="mt-1 line-clamp-2 text-[11.5px] leading-relaxed text-[#5B646C]">
                      {app.subtitle}
                    </p>
                  </div>

                  <div className="mt-3.5 flex items-center justify-between gap-2 border-t border-[#F1F5F9] pt-2.5 text-[10px] font-medium text-[#64748B]">
                    <span className="font-mono tracking-tight">{cleanFooter}</span>
                    {isFocus && (
                      <span
                        title="Recommended for your active role"
                        className="inline-flex h-2 w-2 shrink-0 rounded-full bg-[#0F4C3A]"
                        aria-label="Role focus"
                      />
                    )}
                  </div>
                </Link>
              );
            })}
          </nav>
        )}

        {/* Lab Epoch Controls (clean bottom bar) */}
        {resetSeedSlot && <div className="pt-1">{resetSeedSlot}</div>}
      </div>
    </BssWelcomeFlow>
  );
}
