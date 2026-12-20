"use client";

import { useMemo, useRef, useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import {
  AlertTriangle,
  ArrowDownUp,
  ArrowRight,
  Calculator,
  CheckCircle2,
  Coins,
  Landmark,
  Layers,
  LayoutDashboard,
  Lock,
  Play,
  RefreshCw,
} from "lucide-react";
import { formatMinor } from "@/lib/money";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  StatusBarChevron,
  type StatusStage,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import {
  declareDistributionAction,
  redeemPoolAction,
  settleDistributionBatchAction,
  subscribePoolAction,
} from "./actions";

export interface PoolLotDto {
  lotId: string;
  subscribedDate: string;
  originalPrincipalMinor: string;
  remainingPrincipalMinor: string;
  journalEntryId: string;
}

export interface PoolActivityDto {
  activityId: string;
  type: "SUBSCRIBE" | "REDEEM" | "DISTRIBUTION_PAYOUT";
  amountMinor: string;
  businessDate: string;
  journalEntryId: string | null;
  referenceId: string | null;
  note: string;
  createdAtIso: string;
}

export interface PoolPositionDto {
  posId: string;
  officeId: string;
  partyId: string;
  partyName: string;
  productCode: "DST-POOL-A" | "EQ-SHARES-01";
  poolType: "DST_MUDHARABAH" | "MEMBER_SHARES";
  assetCode: "USD";
  status: "ACTIVE" | "CLOSED";
  linkedDepositAccountId: string;
  principalMinor: string;
  lockInDays: number;
  minimumActiveDays: number;
  lots: PoolLotDto[];
  activities: PoolActivityDto[];
  totalDistributedMinor: string;
  openedBusinessDate: string;
  closedBusinessDate: string | null;
  lastActivityBusinessDate: string;
  version: number;
  createdAtIso: string;
  updatedAtIso: string;
}

export interface DistributionRunDto {
  runId: string;
  officeId: string;
  productCode: "DST-POOL-A" | "EQ-SHARES-01";
  poolType: "DST_MUDHARABAH" | "MEMBER_SHARES";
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
  status: "DECLARED" | "SETTLING" | "SETTLED";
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

export interface DistributionItemDto {
  itemId: string;
  runId: string;
  officeId: string;
  posId: string;
  partyId: string;
  linkedDepositAccountId: string;
  productCode: "DST-POOL-A" | "EQ-SHARES-01";
  assetCode: "USD";
  weightUnitDays: string;
  payoutMinor: string;
  status: "INITIATED" | "POSTED" | "FAILED";
  settlementJournalEntryId: string | null;
  errorCode: string | null;
  errorMessage: string | null;
  attempts: number;
  settledBusinessDate: string | null;
  createdAtIso: string;
  updatedAtIso: string;
}

export interface PoolsWorkbenchState {
  tenantId: string;
  epochId: string;
  officeId: string;
  actorId: string;
  role: string;
  businessDate: string;
  dayStatus: string;
  positions: PoolPositionDto[];
  runs: DistributionRunDto[];
  items: DistributionItemDto[];
  activeParties: Array<{
    partyId: string;
    legalName: string;
    partyType: string;
  }>;
  activeUsdDeposits: Array<{
    accountId: string;
    accountNumber: string;
    partyId: string;
    availableBalanceMinor: string;
  }>;
  glSummary: {
    dstPoolGlCode: string;
    dstExpenseGlCode: string;
    dstClearingGlCode: string;
    eqPaidInGlCode: string;
    eqDividendGlCode: string;
    eqClearingGlCode: string;
  };
}

type WorkbenchTab = "OVERVIEW" | "POSITIONS" | "HAMILTON" | "SETTLEMENT";

function fmtUsd(minorStr: string): string {
  try {
    return formatMinor(BigInt(minorStr), "USD");
  } catch {
    return "$0.00";
  }
}

export function PoolsWorkbench({
  initialData,
  initialError,
}: {
  initialData: PoolsWorkbenchState;
  initialError: string | null;
}) {
  const router = useRouter();
  const [activeTab, setActiveTab] = useState<WorkbenchTab>("OVERVIEW");
  useSyncAppSubMenu(activeTab, setActiveTab);
  const [isPending, startTransition] = useTransition();
  const [banner, setBanner] = useState<{
    kind: "success" | "error";
    text: string;
  } | null>(
    initialError ? { kind: "error", text: initialError } : null
  );

  // Subscribe form state
  const [subProduct, setSubProduct] = useState<"DST-POOL-A" | "EQ-SHARES-01">(
    "DST-POOL-A"
  );
  const [subPosId, setSubPosId] = useState("");
  const [subPartyId, setSubPartyId] = useState(
    initialData.activeParties[0]?.partyId ?? ""
  );
  const [subDepositId, setSubDepositId] = useState(
    initialData.activeUsdDeposits.find(
      (d) => d.partyId === initialData.activeParties[0]?.partyId
    )?.accountId ?? ""
  );
  const [subPaymentType, setSubPaymentType] = useState<"CASH" | "DEPOSIT_AUTO">(
    "DEPOSIT_AUTO"
  );
  const [subAmountStr, setSubAmountStr] = useState("1000.00");
  const [subLockInDays, setSubLockInDays] = useState("30");
  const [subMinActiveDays, setSubMinActiveDays] = useState("0");
  const [subNote, setSubNote] = useState("");

  // Redeem form state
  const [redPosId, setRedPosId] = useState(
    initialData.positions.find((p) => p.status === "ACTIVE")?.posId ?? ""
  );
  const [redAmountStr, setRedAmountStr] = useState("100.00");
  const [redCloseIfZero, setRedCloseIfZero] = useState(true);
  const [redNote, setRedNote] = useState("");

  // Declare distribution form state
  const [distProduct, setDistProduct] = useState<"DST-POOL-A" | "EQ-SHARES-01">(
    "DST-POOL-A"
  );
  const [distStart, setDistStart] = useState(initialData.businessDate);
  const [distEnd, setDistEnd] = useState(initialData.businessDate);
  const [distGrossStr, setDistGrossStr] = useState("500.00");
  const [distNisbahBps, setDistNisbahBps] = useState("7000");
  const [distStepMinor, setDistStepMinor] = useState("1");
  const [distNote, setDistNote] = useState("");

  // Settlement monitor state
  const [selectedRunId, setSelectedRunId] = useState(
    initialData.runs[0]?.runId ?? ""
  );
  const [maxItemsPerPass, setMaxItemsPerPass] = useState("100");

  const partyDeposits = useMemo(() => {
    if (!subPartyId) return initialData.activeUsdDeposits;
    return initialData.activeUsdDeposits.filter(
      (d) => d.partyId === subPartyId
    );
  }, [initialData.activeUsdDeposits, subPartyId]);

  const activePositions = useMemo(
    () => initialData.positions.filter((p) => p.status === "ACTIVE"),
    [initialData.positions]
  );

  const kpis = useMemo(() => {
    let dstPrincipal = 0n;
    let eqPrincipal = 0n;
    let dstCount = 0;
    let eqCount = 0;
    for (const p of initialData.positions) {
      if (p.status !== "ACTIVE") continue;
      if (p.productCode === "DST-POOL-A") {
        dstPrincipal += BigInt(p.principalMinor);
        dstCount += 1;
      } else {
        eqPrincipal += BigInt(p.principalMinor);
        eqCount += 1;
      }
    }
    let pendingClearing = 0n;
    let openRuns = 0;
    for (const r of initialData.runs) {
      if (r.status !== "SETTLED") {
        openRuns += 1;
        pendingClearing += BigInt(r.remainingMinor);
      }
    }
    return {
      dstPrincipal: dstPrincipal.toString(10),
      eqPrincipal: eqPrincipal.toString(10),
      dstCount,
      eqCount,
      pendingClearing: pendingClearing.toString(10),
      openRuns,
    };
  }, [initialData.positions, initialData.runs]);

  const selectedRunItems = useMemo(() => {
    if (!selectedRunId) return initialData.items;
    return initialData.items.filter((i) => i.runId === selectedRunId);
  }, [initialData.items, selectedRunId]);

  const activeBatchRun = useMemo(() => {
    if (selectedRunId) {
      return initialData.runs.find((r) => r.runId === selectedRunId) ?? null;
    }
    return initialData.runs[0] ?? null;
  }, [initialData.runs, selectedRunId]);

  const hamiltonStages: StatusStage[] = useMemo(() => {
    const status = activeBatchRun?.status;
    if (status === "SETTLED") {
      return [
        { id: "DECLARED", label: "Declared", state: "completed" },
        { id: "SETTLING", label: "Settling", state: "completed" },
        { id: "SETTLED", label: "Settled", state: "active" },
      ];
    }
    if (status === "SETTLING") {
      return [
        { id: "DECLARED", label: "Declared", state: "completed" },
        { id: "SETTLING", label: "Settling", state: "active" },
        { id: "SETTLED", label: "Settled", state: "upcoming" },
      ];
    }
    return [
      { id: "DECLARED", label: "Declared", state: "active" },
      { id: "SETTLING", label: "Settling", state: "upcoming" },
      { id: "SETTLED", label: "Settled", state: "upcoming" },
    ];
  }, [activeBatchRun]);

  const inFlightRef = useRef(false);

  function nextClientIdempotencyKey(prefix: string): string {
    const uuid =
      typeof crypto !== "undefined" && typeof crypto.randomUUID === "function"
        ? crypto.randomUUID()
        : `${Date.now()}-${Math.floor(performance.now() * 1000)}`;
    return `${prefix}:${uuid}`;
  }

  function handleSubscribe(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    const idempotencyKey = nextClientIdempotencyKey("pool-sub");
    startTransition(async () => {
      try {
        setBanner(null);
        const res = await subscribePoolAction({
          posId: subPosId || undefined,
          partyId: subPartyId,
          productCode: subProduct,
          linkedDepositAccountId:
            subDepositId || partyDeposits[0]?.accountId || "",
          paymentType: subPaymentType,
          amountStr: subAmountStr,
          lockInDays: Number(subLockInDays) || 30,
          minimumActiveDays: Number(subMinActiveDays) || 0,
          note: subNote || undefined,
          idempotencyKey,
        });
        if (!res.ok) {
          setBanner({
            kind: "error",
            text: `${res.code}: ${res.message}`,
          });
          return;
        }
        if (res.data.status === "AWAITING_APPROVAL") {
          setBanner({
            kind: "success",
            text: `AWAITING_APPROVAL — Pool subscription staged for 4-Eyes Checker review (Command ${res.data.commandId}).`,
          });
        } else {
          setBanner({
            kind: "success",
            text: `Subscribed ${res.data.posId ?? ""} (lot ${res.data.lotId ?? ""}) — status: ${res.data.status}.`,
          });
        }
        setSubPosId("");
        setSubNote("");
        router.refresh();
      } catch (err: unknown) {
        setBanner({
          kind: "error",
          text:
            err instanceof Error
              ? err.message
              : "Unexpected transport error during pool subscription.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleRedeem(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    const idempotencyKey = nextClientIdempotencyKey("pool-red");
    startTransition(async () => {
      try {
        setBanner(null);
        const res = await redeemPoolAction({
          posId: redPosId,
          amountStr: redAmountStr,
          closeIfZero: redCloseIfZero,
          note: redNote || undefined,
          idempotencyKey,
        });
        if (!res.ok) {
          setBanner({
            kind: "error",
            text: `${res.code}: ${res.message}`,
          });
          return;
        }
        if (res.data.status === "AWAITING_APPROVAL") {
          setBanner({
            kind: "success",
            text: `AWAITING_APPROVAL — Pool redemption staged for 4-Eyes Checker review (Command ${res.data.commandId}).`,
          });
        } else {
          setBanner({
            kind: "success",
            text: `Redeemed ${res.data.posId ?? ""} — remaining principal: ${fmtUsd(res.data.remainingPrincipalMinor ?? "0")} (${res.data.status}).`,
          });
        }
        setRedNote("");
        router.refresh();
      } catch (err: unknown) {
        setBanner({
          kind: "error",
          text:
            err instanceof Error
              ? err.message
              : "Unexpected transport error during pool redemption.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleDeclare(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    const idempotencyKey = nextClientIdempotencyKey("pool-dist");
    startTransition(async () => {
      try {
        setBanner(null);
        const res = await declareDistributionAction({
          productCode: distProduct,
          periodStartDate: distStart,
          periodEndDate: distEnd,
          grossPoolProfitStr: distGrossStr,
          investorNisbahBps:
            distProduct === "EQ-SHARES-01" ? 10000 : Number(distNisbahBps),
          roundingStepMinor: distStepMinor || "1",
          note: distNote || undefined,
          idempotencyKey,
        });
        if (!res.ok) {
          setBanner({
            kind: "error",
            text: `${res.code}: ${res.message}`,
          });
          return;
        }
        if (res.data.status === "AWAITING_APPROVAL") {
          setBanner({
            kind: "success",
            text: `AWAITING_APPROVAL — Distribution declaration staged for 4-Eyes Checker review (Command ${res.data.commandId}).`,
          });
        } else {
          setBanner({
            kind: "success",
            text: `Declared distribution ${res.data.runId ?? ""} (${res.data.itemCount ?? 0} item(s)) — status: ${res.data.status}.`,
          });
        }
        if (res.data.runId) {
          setSelectedRunId(res.data.runId);
        }
        setDistNote("");
        router.refresh();
      } catch (err: unknown) {
        setBanner({
          kind: "error",
          text:
            err instanceof Error
              ? err.message
              : "Unexpected transport error declaring profit distribution.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleSettleBatch(runId: string) {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    const idempotencyKey = nextClientIdempotencyKey("pool-settle");
    startTransition(async () => {
      try {
        setBanner(null);
        const res = await settleDistributionBatchAction({
          runId,
          maxItemsPerPass: Number(maxItemsPerPass) || 100,
          idempotencyKey,
        });
        if (!res.ok) {
          setBanner({
            kind: "error",
            text: `${res.code}: ${res.message}`,
          });
          return;
        }
        setBanner({
          kind: "success",
          text: `Run ${res.data.runId}: posted ${res.data.postedInPass}, failed ${res.data.failedInPass}, skipped ${res.data.skippedAlreadyPosted} -> ${res.data.finalStatus} (remaining: ${fmtUsd(res.data.remainingMinor)}).`,
        });
        router.refresh();
      } catch (err: unknown) {
        setBanner({
          kind: "error",
          text:
            err instanceof Error
              ? err.message
              : "Unexpected transport error settling distribution batch.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  return (
    <div className="min-h-full bg-[#f8f9fa] text-[#0f172a]">
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          { label: "Investment Pools" },
          {
            label:
              activeTab === "OVERVIEW"
                ? "Overview"
                : activeTab === "POSITIONS"
                  ? "Positions"
                  : activeTab === "HAMILTON"
                    ? "Hamilton Engine"
                    : "Settlements",
          },
        ]}
        primaryActionLabel={
          activeTab === "HAMILTON" ? "Back to Overview" : "Run Hamilton"
        }
        onPrimaryAction={() =>
          setActiveTab(activeTab === "HAMILTON" ? "OVERVIEW" : "HAMILTON")
        }
      />

      {(activeTab === "HAMILTON" || activeTab === "SETTLEMENT") && (
        <StatusBarChevron
          stages={hamiltonStages}
          actions={
            <div className="flex flex-wrap items-center gap-2 text-xs">
              <span className="inline-flex items-center gap-1.5 font-medium text-[#0f172a]">
                <Landmark className="h-3.5 w-3.5 text-[#0f4c3a]" aria-hidden="true" />
                Hamilton Profit Distribution Batch
              </span>
              {activeBatchRun ? (
                <>
                  <span className="font-mono text-[11px] text-[#334155]">
                    {activeBatchRun.runId}
                  </span>
                  <StatusBadge status={activeBatchRun.status} />
                  {activeBatchRun.status !== "SETTLED" && (
                    <button
                      type="button"
                      disabled={isPending}
                      onClick={() => handleSettleBatch(activeBatchRun.runId)}
                      className="inline-flex h-[27px] items-center gap-1 rounded bg-[#0f4c3a] px-2.5 text-[11px] font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:opacity-50"
                    >
                      <Play className="h-3 w-3" aria-hidden="true" />
                      Settle Batch
                    </button>
                  )}
                </>
              ) : (
                <span className="text-[11px] text-[#334155]">
                  No batch declared yet
                </span>
              )}
            </div>
          }
        />
      )}

      <div className="space-y-5 p-4 lg:p-6">
        {banner && (
          <div
            className={`flex items-start gap-2 rounded-md border p-3 text-xs ${
              banner.kind === "success"
                ? "border-[#008818]/30 bg-[rgba(0,169,69,0.08)] text-[#0f172a]"
                : "border-[#d23f3a]/30 bg-[rgba(239,68,68,0.08)] text-[#0f172a]"
            }`}
          >
            {banner.kind === "success" ? (
              <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[#008818]" aria-hidden="true" />
            ) : (
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-[#d23f3a]" aria-hidden="true" />
            )}
            <span>{banner.text}</span>
          </div>
        )}

        {/* Tab Switcher (mobile/tablet only; desktop uses Odoo 19 top bar sub-menus) */}
        <div className="flex flex-wrap gap-1 border-b border-[#dee2e6] lg:hidden">
          <button
            type="button"
            onClick={() => setActiveTab("OVERVIEW")}
            className={`inline-flex items-center gap-2 border-b-2 px-4 py-2.5 text-xs font-semibold transition-colors ${
              activeTab === "OVERVIEW"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <LayoutDashboard className="h-3.5 w-3.5" aria-hidden="true" />
            Overview
          </button>
          <button
            type="button"
            onClick={() => setActiveTab("POSITIONS")}
            className={`inline-flex items-center gap-2 border-b-2 px-4 py-2.5 text-xs font-semibold transition-colors ${
              activeTab === "POSITIONS"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <Layers className="h-3.5 w-3.5" aria-hidden="true" />
            Pool Accounts &amp; Lock-In Lots
          </button>
          <button
            type="button"
            onClick={() => setActiveTab("HAMILTON")}
            className={`inline-flex items-center gap-2 border-b-2 px-4 py-2.5 text-xs font-semibold transition-colors ${
              activeTab === "HAMILTON"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <Calculator className="h-3.5 w-3.5" aria-hidden="true" />
            Hamilton Distribution Studio
          </button>
          <button
            type="button"
            onClick={() => setActiveTab("SETTLEMENT")}
            className={`inline-flex items-center gap-2 border-b-2 px-4 py-2.5 text-xs font-semibold transition-colors ${
              activeTab === "SETTLEMENT"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <Coins className="h-3.5 w-3.5" aria-hidden="true" />
            Clearing Batch Settlement Monitor
          </button>
        </div>

        {/* OVERVIEW LANDING TAB */}
        {activeTab === "OVERVIEW" && (
          <div className="space-y-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0f4c3a] bg-white p-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                    Active DST Pool Principal
                  </span>
                  <span className="inline-flex items-center gap-1 rounded border border-[#ced4da] bg-[#f8f9fa] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#334155] mizan-tabular">
                    {kpis.dstCount} units
                  </span>
                </div>
                <div className="mt-2 text-right font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {fmtUsd(kpis.dstPrincipal)}
                </div>
                <div className="mt-1 flex items-center justify-between font-mono text-[11px] text-[#5b646c]">
                  <span>DST-POOL-A</span>
                  <span>GL {initialData.glSummary.dstPoolGlCode}</span>
                </div>
              </div>

              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0a5c56] bg-white p-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                    Active Member Share Equity
                  </span>
                  <span className="inline-flex items-center gap-1 rounded border border-[#ced4da] bg-[#f8f9fa] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#334155] mizan-tabular">
                    {kpis.eqCount} units
                  </span>
                </div>
                <div className="mt-2 text-right font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {fmtUsd(kpis.eqPrincipal)}
                </div>
                <div className="mt-1 flex items-center justify-between font-mono text-[11px] text-[#5b646c]">
                  <span>EQ-SHARES-01</span>
                  <span>GL {initialData.glSummary.eqPaidInGlCode}</span>
                </div>
              </div>

              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0f4c3a] bg-white p-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                    Pending Clearing Payable
                  </span>
                  <StatusBadge
                    status={BigInt(kpis.pendingClearing) > 0n ? "PENDING" : "BALANCED"}
                    label={BigInt(kpis.pendingClearing) > 0n ? "PENDING" : "CLEARED"}
                  />
                </div>
                <div className="mt-2 text-right font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {fmtUsd(kpis.pendingClearing)}
                </div>
                <div className="mt-1 flex items-center justify-between font-mono text-[11px] text-[#5b646c]">
                  <span>Clearing Liability</span>
                  <span>GL {initialData.glSummary.dstClearingGlCode}</span>
                </div>
              </div>

              <div className="rounded-md border border-[#dee2e6] border-l-[3px] border-l-[#0a5c56] bg-white p-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                    Open Distribution Runs
                  </span>
                  <span className="font-mono text-[10px] font-semibold text-[#0a5c56] mizan-tabular">
                    {initialData.runs.length} total
                  </span>
                </div>
                <div className="mt-2 text-right font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {kpis.openRuns}
                </div>
                <div className="mt-1 flex items-center justify-between text-[11px] text-[#5b646c]">
                  <span>Hamilton batches</span>
                  <span className="font-mono mizan-tabular">{initialData.items.length} items</span>
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
                <div className="flex items-center justify-between border-b border-[#e9ecef] pb-3">
                  <div>
                    <h2 className="text-sm font-bold text-[#0f172a]">Mudharabah DST &amp; Equity Pool Policy</h2>
                    <p className="text-xs text-[#5b646c]">
                      Temporary Syirkah Funds segregated from Wadiah liabilities ({initialData.officeId})
                    </p>
                  </div>
                  <span className="inline-flex items-center gap-1 rounded-full border border-[#0a5c56]/25 bg-[#0a5c56]/10 px-2.5 py-0.5 text-[10.5px] font-semibold text-[#0a5c56]">
                    <Lock className="h-3 w-3" aria-hidden="true" />
                    30-Day Lock-In
                  </span>
                </div>
                <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3 text-xs">
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[#5b646c]">DST GL Accounts</div>
                    <div className="mt-1 font-mono font-bold text-[#0f4c3a]">
                      {initialData.glSummary.dstPoolGlCode} / {initialData.glSummary.dstExpenseGlCode} / {initialData.glSummary.dstClearingGlCode}
                    </div>
                  </div>
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[#5b646c]">Equity GL Accounts</div>
                    <div className="mt-1 font-mono font-bold text-[#0a5c56]">
                      {initialData.glSummary.eqPaidInGlCode} / {initialData.glSummary.eqDividendGlCode} / {initialData.glSummary.eqClearingGlCode}
                    </div>
                  </div>
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[#5b646c]">Latest Batch</div>
                    <div className="mt-1 font-mono font-bold text-[#0f172a]">
                      {activeBatchRun ? activeBatchRun.status : "NONE"}
                    </div>
                  </div>
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
                <div className="border-b border-[#e9ecef] pb-3">
                  <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                  <p className="text-xs text-[#5b646c]">Open positions, run profit sharing, or settle batches</p>
                </div>
                <div className="mt-3 space-y-2">
                  {[
                    {
                      tab: "POSITIONS" as WorkbenchTab,
                      title: "Pool Positions & Lock-In Lots",
                      desc: `Manage ${initialData.positions.length} DST & equity position(s)`,
                      icon: Layers,
                    },
                    {
                      tab: "HAMILTON" as WorkbenchTab,
                      title: "Hamilton Profit Engine",
                      desc: "Calculate exact day-weighted profit distribution",
                      icon: Calculator,
                    },
                    {
                      tab: "SETTLEMENT" as WorkbenchTab,
                      title: "Settlement Monitor",
                      desc: `Track ${initialData.runs.length} batch run(s) & payouts`,
                      icon: Coins,
                    },
                  ].map((action) => {
                    const Icon = action.icon;
                    return (
                      <button
                        key={action.tab}
                        type="button"
                        onClick={() => setActiveTab(action.tab)}
                        className="group flex w-full items-center justify-between gap-3 rounded-lg border border-[#dee2e6] bg-[#f8f9fa] px-3.5 py-2.5 text-left transition-colors hover:border-[#0f4c3a]/40 hover:bg-[#e6f4f1]/60"
                      >
                        <div className="flex min-w-0 items-center gap-3">
                          <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md border border-[#dee2e6] bg-white text-[#0f4c3a]">
                            <Icon className="h-4 w-4" aria-hidden="true" />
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

            <div className="rounded-lg border border-[#dee2e6] bg-white">
              <div className="flex items-center justify-between border-b border-[#e9ecef] px-5 py-3">
                <h2 className="text-sm font-bold text-[#0f172a]">Active Pool Positions</h2>
                <button
                  type="button"
                  onClick={() => setActiveTab("POSITIONS")}
                  className="text-xs font-semibold text-[#0f4c3a] hover:underline"
                >
                  View all positions →
                </button>
              </div>
              {initialData.positions.length === 0 ? (
                <div className="px-5 py-6 text-center text-xs text-[#5b646c]">No pool positions recorded yet.</div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full text-left text-xs">
                    <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                      <tr>
                        <th className="px-4 py-2">Position ID</th>
                        <th className="px-4 py-2">Investor</th>
                        <th className="px-4 py-2">Product</th>
                        <th className="px-4 py-2 text-right">Principal</th>
                        <th className="px-4 py-2">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#f1f3f5]">
                      {initialData.positions.slice(0, 5).map((pos) => (
                        <tr
                          key={pos.posId}
                          onClick={() => setActiveTab("POSITIONS")}
                          className="cursor-pointer hover:bg-[#e6f4f1]/40"
                        >
                          <td className="px-4 py-2 font-mono font-bold text-[#0f4c3a]">{pos.posId}</td>
                          <td className="px-4 py-2 text-[#212529]">{pos.partyName}</td>
                          <td className="px-4 py-2 font-mono text-[#5b646c]">{pos.productCode}</td>
                          <td className="px-4 py-2 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                            {fmtUsd(pos.principalMinor)}
                          </td>
                          <td className="px-4 py-2"><StatusBadge status={pos.status} /></td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          </div>
        )}

        {/* TAB 1: Positions & Lots */}
        {activeTab === "POSITIONS" && (
          <div className="space-y-5">
            <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
              {/* Subscribe Form */}
              <form
                onSubmit={handleSubscribe}
                className="space-y-4 rounded-md border border-[#dee2e6] bg-white p-5"
              >
                <div className="flex items-center justify-between border-b border-[#dee2e6] pb-3">
                  <div className="flex items-center gap-2 text-sm font-semibold text-[#0f172a]">
                    <ArrowDownUp className="h-4 w-4 text-[#0f4c3a]" aria-hidden="true" />
                    Subscribe / Top-Up Pool Position
                  </div>
                  <span className="inline-flex items-center gap-1 rounded-full border border-[#0a5c56]/25 bg-[#0a5c56]/10 px-2 py-0.5 text-[10px] font-semibold text-[#0a5c56]">
                    <Lock className="h-2.5 w-2.5" aria-hidden="true" />
                    30d default lock-in
                  </span>
                </div>
                <div className="grid grid-cols-2 gap-3">
                  <label className="text-xs font-medium text-[#334155]">
                    Product
                    <select
                      value={subProduct}
                      onChange={(e) =>
                        setSubProduct(
                          e.target.value as "DST-POOL-A" | "EQ-SHARES-01"
                        )
                      }
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    >
                      <option value="DST-POOL-A">DST-POOL-A (Mudharabah)</option>
                      <option value="EQ-SHARES-01">EQ-SHARES-01 (Equity)</option>
                    </select>
                  </label>
                  <label className="text-xs font-medium text-[#334155]">
                    Payment Type
                    <select
                      value={subPaymentType}
                      onChange={(e) =>
                        setSubPaymentType(
                          e.target.value as "CASH" | "DEPOSIT_AUTO"
                        )
                      }
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    >
                      <option value="DEPOSIT_AUTO">DEPOSIT_AUTO (GL 2110)</option>
                      <option value="CASH">CASH (GL 1110)</option>
                    </select>
                  </label>
                  <label className="text-xs font-medium text-[#334155]">
                    Party (ACTIVE)
                    <select
                      value={subPartyId}
                      onChange={(e) => {
                        const nextParty = e.target.value;
                        setSubPartyId(nextParty);
                        const firstDep = initialData.activeUsdDeposits.find(
                          (d) => d.partyId === nextParty
                        );
                        setSubDepositId(firstDep?.accountId ?? "");
                      }}
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                      required
                    >
                      <option value="">Select party...</option>
                      {initialData.activeParties.map((p) => (
                        <option key={p.partyId} value={p.partyId}>
                          {p.legalName} ({p.partyId})
                        </option>
                      ))}
                    </select>
                  </label>
                  <label className="text-xs font-medium text-[#334155]">
                    Linked USD Deposit
                    <select
                      value={subDepositId}
                      onChange={(e) => setSubDepositId(e.target.value)}
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                      required
                    >
                      <option value="">Select deposit...</option>
                      {partyDeposits.map((d) => (
                        <option key={d.accountId} value={d.accountId}>
                          {d.accountNumber} ({fmtUsd(d.availableBalanceMinor)})
                        </option>
                      ))}
                    </select>
                  </label>
                  <label className="text-xs font-medium text-[#334155]">
                    Amount (USD)
                    <input
                      type="text"
                      value={subAmountStr}
                      onChange={(e) => setSubAmountStr(e.target.value)}
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] mizan-tabular focus:border-[#0f4c3a] focus:outline-none"
                      required
                    />
                  </label>
                  <label className="text-xs font-medium text-[#334155]">
                    Existing Position ID (optional top-up)
                    <input
                      type="text"
                      value={subPosId}
                      onChange={(e) => setSubPosId(e.target.value)}
                      placeholder="Auto-generate if empty"
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    />
                  </label>
                  <label className="text-xs font-medium text-[#334155]">
                    Lock-In Days
                    <input
                      type="number"
                      min={0}
                      value={subLockInDays}
                      onChange={(e) => setSubLockInDays(e.target.value)}
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] mizan-tabular focus:border-[#0f4c3a] focus:outline-none"
                    />
                  </label>
                  <label className="text-xs font-medium text-[#334155]">
                    Min Active Days
                    <input
                      type="number"
                      min={0}
                      value={subMinActiveDays}
                      onChange={(e) => setSubMinActiveDays(e.target.value)}
                      className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] mizan-tabular focus:border-[#0f4c3a] focus:outline-none"
                    />
                  </label>
                </div>
                <label className="block text-xs font-medium text-[#334155]">
                  Note
                  <input
                    type="text"
                    value={subNote}
                    onChange={(e) => setSubNote(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </label>
                <button
                  type="submit"
                  disabled={isPending}
                  className="inline-flex h-[34px] items-center gap-2 rounded-md bg-[#0f4c3a] px-4 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:opacity-50"
                >
                  Subscribe
                </button>
              </form>

              {/* Redeem Form */}
              <form
                onSubmit={handleRedeem}
                className="space-y-4 rounded-md border border-[#dee2e6] bg-white p-5"
              >
                <div className="flex items-center gap-2 border-b border-[#dee2e6] pb-3 text-sm font-semibold text-[#0f172a]">
                  <Lock className="h-4 w-4 text-[#0a5c56]" aria-hidden="true" />
                  Redeem Unlocked Principal (FIFO)
                </div>
                <label className="block text-xs font-medium text-[#334155]">
                  Active Pool Position
                  <select
                    value={redPosId}
                    onChange={(e) => setRedPosId(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    required
                  >
                    <option value="">Select position...</option>
                    {activePositions.map((p) => (
                      <option key={p.posId} value={p.posId}>
                        {p.posId} — {p.partyName} ({fmtUsd(p.principalMinor)})
                      </option>
                    ))}
                  </select>
                </label>
                <label className="block text-xs font-medium text-[#334155]">
                  Redemption Amount (USD)
                  <input
                    type="text"
                    value={redAmountStr}
                    onChange={(e) => setRedAmountStr(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] mizan-tabular focus:border-[#0f4c3a] focus:outline-none"
                    required
                  />
                </label>
                <label className="flex items-center gap-2 text-xs text-[#334155]">
                  <input
                    type="checkbox"
                    checked={redCloseIfZero}
                    onChange={(e) => setRedCloseIfZero(e.target.checked)}
                    className="rounded border-[#ced4da] accent-[#0f4c3a]"
                  />
                  Close position automatically if principal reaches $0.00
                </label>
                <label className="block text-xs font-medium text-[#334155]">
                  Note
                  <input
                    type="text"
                    value={redNote}
                    onChange={(e) => setRedNote(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </label>
                <button
                  type="submit"
                  disabled={isPending}
                  className="inline-flex h-[34px] items-center gap-2 rounded-md border border-[#0f4c3a] bg-white px-4 text-xs font-semibold text-[#0f4c3a] transition-colors hover:bg-[#e6f0ec] disabled:opacity-50"
                >
                  Redeem Principal
                </button>
              </form>
            </div>

            {/* Positions & Lots Table */}
            <div className="overflow-x-auto rounded-md border border-[#dee2e6] bg-white">
              <table className="min-w-full divide-y divide-[#dee2e6] text-xs">
                <thead className="sticky top-0 z-10 h-[40px] bg-[#f8f9fa] text-left text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-4">Position</th>
                    <th className="px-4">Product</th>
                    <th className="px-4">Party</th>
                    <th className="px-4 text-right">Principal</th>
                    <th className="px-4 text-right">Distributed</th>
                    <th className="px-4">Lock-In / Min Days</th>
                    <th className="px-4">Lots</th>
                    <th className="px-4">Status</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {initialData.positions.length === 0 ? (
                    <tr>
                      <td
                        colSpan={8}
                        className="px-4 py-8 text-center text-[#334155]"
                      >
                        No pool positions in office {initialData.officeId} yet.
                      </td>
                    </tr>
                  ) : (
                    initialData.positions.map((pos) => (
                      <tr key={pos.posId} className="min-h-[40px] hover:bg-[#f8f9fa]">
                        <td className="px-4 py-2.5 font-mono font-semibold text-[#0f172a]">
                          {pos.posId}
                        </td>
                        <td className="px-4 py-2.5 font-mono text-[#334155]">
                          {pos.productCode}
                        </td>
                        <td className="px-4 py-2.5">
                          <div className="font-medium text-[#0f172a]">
                            {pos.partyName}
                          </div>
                          <div className="font-mono text-[11px] text-[#0a5c56]">
                            {pos.linkedDepositAccountId}
                          </div>
                        </td>
                        <td className="px-4 py-2.5 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                          {fmtUsd(pos.principalMinor)}
                        </td>
                        <td className="px-4 py-2.5 text-right font-mono font-medium text-[#0a5c56] mizan-tabular">
                          {fmtUsd(pos.totalDistributedMinor)}
                        </td>
                        <td className="px-4 py-2.5">
                          <span className="inline-flex items-center gap-1 rounded-full border border-[#0a5c56]/25 bg-[#0a5c56]/10 px-2 py-0.5 font-mono text-[10px] font-semibold text-[#0a5c56] whitespace-nowrap">
                            <Lock className="h-2.5 w-2.5" aria-hidden="true" />
                            {pos.lockInDays}d / {pos.minimumActiveDays}d
                          </span>
                        </td>
                        <td className="px-4 py-2.5 font-mono text-[11px] text-[#334155] mizan-tabular">
                          {pos.lots.map((l) => (
                            <div key={l.lotId}>
                              {l.subscribedDate}: {fmtUsd(l.remainingPrincipalMinor)}
                            </div>
                          ))}
                        </td>
                        <td className="px-4 py-2.5">
                          <StatusBadge status={pos.status} />
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* TAB 2: Hamilton Distribution Studio */}
        {activeTab === "HAMILTON" && (
          <div className="space-y-5">
            <form
              onSubmit={handleDeclare}
              className="space-y-4 rounded-md border border-[#dee2e6] bg-white p-5"
            >
              <div className="flex items-center justify-between border-b border-[#dee2e6] pb-3">
                <div className="flex items-center gap-2 text-sm font-semibold text-[#0f172a]">
                  <Calculator className="h-4 w-4 text-[#0f4c3a]" aria-hidden="true" />
                  Declare Exact BigInt Hamilton Distribution
                </div>
                <span className="font-mono text-[11px] text-[#334155]">
                  STAGED &rarr; AWAITING APPROVAL &rarr; SETTLED
                </span>
              </div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <label className="text-xs font-medium text-[#334155]">
                  Pool Product
                  <select
                    value={distProduct}
                    onChange={(e) => {
                      const next = e.target.value as
                        | "DST-POOL-A"
                        | "EQ-SHARES-01";
                      setDistProduct(next);
                      if (next === "EQ-SHARES-01") setDistNisbahBps("10000");
                    }}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="DST-POOL-A">
                      DST-POOL-A (Expense GL {initialData.glSummary.dstExpenseGlCode})
                    </option>
                    <option value="EQ-SHARES-01">
                      EQ-SHARES-01 (Equity GL {initialData.glSummary.eqDividendGlCode})
                    </option>
                  </select>
                </label>
                <label className="text-xs font-medium text-[#334155]">
                  Period Start (inclusive)
                  <input
                    type="date"
                    value={distStart}
                    onChange={(e) => setDistStart(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    required
                  />
                </label>
                <label className="text-xs font-medium text-[#334155]">
                  Period End (inclusive)
                  <input
                    type="date"
                    value={distEnd}
                    onChange={(e) => setDistEnd(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    required
                  />
                </label>
                <label className="text-xs font-medium text-[#334155]">
                  Gross Pool Profit (USD)
                  <input
                    type="text"
                    value={distGrossStr}
                    onChange={(e) => setDistGrossStr(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] mizan-tabular focus:border-[#0f4c3a] focus:outline-none"
                    required
                  />
                </label>
                <label className="text-xs font-medium text-[#334155]">
                  Investor Nisbah (bps, 10000 = 100%)
                  <input
                    type="number"
                    min={1}
                    max={10000}
                    value={
                      distProduct === "EQ-SHARES-01" ? "10000" : distNisbahBps
                    }
                    disabled={distProduct === "EQ-SHARES-01"}
                    onChange={(e) => setDistNisbahBps(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] mizan-tabular disabled:bg-[#f1f5f9] focus:border-[#0f4c3a] focus:outline-none"
                    required
                  />
                </label>
                <label className="text-xs font-medium text-[#334155]">
                  Rounding Step (minor units)
                  <input
                    type="text"
                    value={distStepMinor}
                    onChange={(e) => setDistStepMinor(e.target.value)}
                    className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] mizan-tabular focus:border-[#0f4c3a] focus:outline-none"
                  />
                </label>
              </div>
              <label className="block text-xs font-medium text-[#334155]">
                Note
                <input
                  type="text"
                  value={distNote}
                  onChange={(e) => setDistNote(e.target.value)}
                  className="mt-1 w-full rounded border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                />
              </label>
              <button
                type="submit"
                disabled={isPending}
                className="inline-flex h-[34px] items-center gap-2 rounded-md bg-[#0f4c3a] px-4 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:opacity-50"
              >
                Declare Distribution Run
              </button>
            </form>

            <div className="overflow-x-auto rounded-md border border-[#dee2e6] bg-white">
              <table className="min-w-full divide-y divide-[#dee2e6] text-xs">
                <thead className="sticky top-0 z-10 h-[40px] bg-[#f8f9fa] text-left text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-4">Run ID</th>
                    <th className="px-4">Product</th>
                    <th className="px-4">Period</th>
                    <th className="px-4 text-right">Declared</th>
                    <th className="px-4 text-right">Nisbah</th>
                    <th className="px-4">GL Debit / Clearing</th>
                    <th className="px-4 text-right">Items</th>
                    <th className="px-4">Status</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {initialData.runs.length === 0 ? (
                    <tr>
                      <td
                        colSpan={8}
                        className="px-4 py-8 text-center text-[#334155]"
                      >
                        No distribution runs declared yet.
                      </td>
                    </tr>
                  ) : (
                    initialData.runs.map((r) => (
                      <tr
                        key={r.runId}
                        onClick={() => setSelectedRunId(r.runId)}
                        className={`h-[40px] cursor-pointer transition-colors hover:bg-[#f8f9fa] ${
                          selectedRunId === r.runId ? "bg-[#e6f0ec]/40" : ""
                        }`}
                      >
                        <td className="px-4 font-mono font-semibold text-[#0a5c56]">
                          {r.runId}
                        </td>
                        <td className="px-4 font-mono text-[#334155]">
                          {r.productCode}
                        </td>
                        <td className="px-4 font-mono text-[#334155]">
                          {r.periodStartDate} &rarr; {r.periodEndDate}
                        </td>
                        <td className="px-4 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                          {fmtUsd(r.totalDeclaredMinor)}
                        </td>
                        <td className="px-4 text-right font-mono text-[#334155] mizan-tabular">
                          {r.investorNisbahBps} bps
                        </td>
                        <td className="px-4 font-mono text-[#334155]">
                          DR {r.debitGlCode} / CR {r.clearingGlCode}
                        </td>
                        <td className="px-4 text-right font-mono text-[#334155] mizan-tabular">
                          {r.postedCount}/{r.itemCount} posted
                          {r.failedCount > 0 ? ` (${r.failedCount} failed)` : ""}
                        </td>
                        <td className="px-4">
                          <StatusBadge status={r.status} />
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* TAB 3: Clearing Batch Settlement Monitor */}
        {activeTab === "SETTLEMENT" && (
          <div className="space-y-5">
            <div className="flex flex-wrap items-end gap-4 rounded-lg border border-[#dee2e6] bg-white p-5">
              <div className="flex flex-col gap-1">
                <label htmlFor="pools-run-filter" className="text-xs font-medium text-[#334155]">
                  Filter by Run
                </label>
                <select
                  id="pools-run-filter"
                  value={selectedRunId}
                  onChange={(e) => setSelectedRunId(e.target.value)}
                  className="h-9 w-64 shrink-0 rounded-md border border-[#ced4da] bg-white px-2.5 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                >
                  <option value="">All runs</option>
                  {initialData.runs.map((r) => (
                    <option key={r.runId} value={r.runId}>
                      {r.runId} ({r.status} · {fmtUsd(r.remainingMinor)} left)
                    </option>
                  ))}
                </select>
              </div>
              <div className="flex flex-col gap-1">
                <label htmlFor="pools-max-items" className="text-xs font-medium text-[#334155]">
                  Max Items / Pass
                </label>
                <input
                  id="pools-max-items"
                  type="number"
                  min={1}
                  max={500}
                  value={maxItemsPerPass}
                  onChange={(e) => setMaxItemsPerPass(e.target.value)}
                  className="h-9 w-32 rounded-md border border-[#ced4da] bg-white px-2.5 font-mono text-xs text-[#0f172a] mizan-tabular focus:border-[#0f4c3a] focus:outline-none"
                />
              </div>
              <button
                type="button"
                disabled={isPending || !selectedRunId || activeBatchRun?.status === "SETTLED"}
                onClick={() => handleSettleBatch(selectedRunId)}
                className="inline-flex h-9 items-center gap-2 rounded-md bg-[#0f4c3a] px-4 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:opacity-50"
              >
                <Play className="h-3.5 w-3.5" aria-hidden="true" />
                Settle Payout Batch
              </button>
            </div>

            <div className="overflow-x-auto rounded-md border border-[#dee2e6] bg-white">
              <table className="min-w-full divide-y divide-[#dee2e6] text-xs">
                <thead className="sticky top-0 z-10 h-[40px] bg-[#f8f9fa] text-left text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-4">Item ID</th>
                    <th className="px-4">Position</th>
                    <th className="px-4">Deposit</th>
                    <th className="px-4 text-right">Weight Unit-Days</th>
                    <th className="px-4 text-right">Payout</th>
                    <th className="px-4 text-right">Attempts</th>
                    <th className="px-4">Status</th>
                    <th className="px-4">JE / Error</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {selectedRunItems.length === 0 ? (
                    <tr>
                      <td
                        colSpan={8}
                        className="px-4 py-8 text-center text-[#334155]"
                      >
                        No distribution items found for the selected filter.
                      </td>
                    </tr>
                  ) : (
                    selectedRunItems.map((item) => (
                      <tr key={item.itemId} className="h-[40px] hover:bg-[#f8f9fa]">
                        <td className="px-4 font-mono font-medium text-[#0f172a]">
                          {item.itemId}
                        </td>
                        <td className="px-4 font-mono text-[#0a5c56]">
                          {item.posId}
                        </td>
                        <td className="px-4 font-mono text-[#334155]">
                          {item.linkedDepositAccountId}
                        </td>
                        <td className="px-4 text-right font-mono text-[#334155] mizan-tabular">
                          {item.weightUnitDays}
                        </td>
                        <td className="px-4 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                          {fmtUsd(item.payoutMinor)}
                        </td>
                        <td className="px-4 text-right font-mono text-[#334155] mizan-tabular">
                          {item.attempts}
                        </td>
                        <td className="px-4">
                          <StatusBadge status={item.status} />
                        </td>
                        <td className="px-4 font-mono text-[#334155]">
                          {item.settlementJournalEntryId
                            ? item.settlementJournalEntryId
                            : item.errorCode
                            ? `${item.errorCode}: ${item.errorMessage ?? ""}`
                            : item.status === "POSTED"
                            ? "No Journal ($0.00 payout)"
                            : "—"}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
