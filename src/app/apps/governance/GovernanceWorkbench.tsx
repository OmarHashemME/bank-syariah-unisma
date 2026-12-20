"use client";

import { useMemo, useRef, useState, useTransition } from "react";
import {
  AlertTriangle,
  ArrowRight,
  CalendarClock,
  Check,
  CheckCircle2,
  ChevronDown,
  ChevronRight,
  Database,
  LayoutDashboard,
  Lock,
  Play,
  RefreshCw,
  Search,
  ShieldAlert,
  ShieldCheck,
  Sliders,
  Unlock,
  X,
  XCircle,
} from "lucide-react";
import { formatMinor, type AssetCode } from "@/lib/money";
import {
  DEMO_OFFICE_LIST,
  type BusinessDayStatus,
  type DemoActorId,
  type DemoActorRole,
} from "@/lib/registry/app-registry";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import {
  advanceBusinessDayAction,
  approveCommandAction,
  createGlClosureAction,
  deleteGlClosureAction,
  getGovernanceWorkbenchDataAction,
  rejectCommandAction,
  seedMakerCheckerConfigsAction,
  updateMakerCheckerConfigAction,
  verifyAuditHashChainAction,
} from "./actions";

export interface CommandSourceDto {
  commandId: string;
  idempotencyKey: string;
  commandKey: string;
  payloadJson: string;
  payloadSha256: string;
  makerId: string;
  checkerId: string | null;
  status:
    | "AWAITING_APPROVAL"
    | "EXECUTING"
    | "PROCESSED"
    | "REJECTED"
    | "ERROR";
  businessDate: string;
  officeId: string;
  tenantId: string;
  amountMinor: string | null;
  assetCode: AssetCode | null;
  expectedVersion: number | null;
  resultBodyJson: string | null;
  rejectionReason: string | null;
  errorCode: string | null;
  errorMessage: string | null;
  submittedAtIso: string;
  resolvedAtIso: string | null;
  version: number;
}

export interface CommandAuditLogDto {
  auditSeq: number;
  auditId: string;
  commandId: string;
  commandKey: string;
  eventType:
    | "DIRECT_EXECUTED"
    | "STAGED_FOR_APPROVAL"
    | "APPROVED_AND_EXECUTED"
    | "REJECTED"
    | "ORCHESTRATOR_COMPLETED"
    | "FAILED";
  actorId: string;
  makerId: string;
  checkerId: string | null;
  officeId: string;
  businessDate: string;
  payloadSha256: string;
  prevHash: string;
  entryHash: string;
  timestampIso: string;
}

export interface AuditChainVerificationDto {
  valid: boolean;
  totalEntries: number;
  headAuditSeq: number;
  headEntryHash: string;
  checkedAtIso: string;
  brokenAtSeq: number | null;
  brokenReason: string | null;
}

export interface GlClosureDto {
  closureId: string;
  officeId: string;
  closingDate: string;
  comments: string | null;
  createdByActorId: string;
  createdAtIso: string;
  active: boolean;
  reopenedByActorId: string | null;
  reopenedAtIso: string | null;
  version: number;
}

export interface GlClosureLatestSentinelDto {
  officeId: string;
  latestClosingDate: string | null;
  latestClosureId: string | null;
  activeClosureDates: string[];
  version: number;
  updatedAtIso: string;
}

export interface MakerCheckerConfigDto {
  commandKey: string;
  domain: string;
  executionMode: "SINGLE_TX_HANDLER" | "MULTI_TX_ORCHESTRATOR";
  policyMode: "DISABLED" | "ALWAYS_REQUIRED" | "THRESHOLD_GATED";
  thresholdMinor: string;
  thresholdAsset: AssetCode;
  updatedByActorId: string;
  updatedAtIso: string;
  version: number;
}

export interface GovernanceWorkbenchState {
  readonly tenantId: string;
  readonly epochId: string;
  readonly officeId: string;
  readonly actorId: DemoActorId;
  readonly role: DemoActorRole;
  readonly businessDate: string;
  readonly cobDate: string;
  readonly dateEpoch: number;
  readonly dayStatus: BusinessDayStatus;
  readonly commands: CommandSourceDto[];
  readonly pendingCount: number;
  readonly auditLogs: CommandAuditLogDto[];
  readonly auditVerification: AuditChainVerificationDto;
  readonly closures: GlClosureDto[];
  readonly latestByOffice: Record<string, GlClosureLatestSentinelDto>;
  readonly policies: MakerCheckerConfigDto[];
  readonly persistedPolicyCount: number;
  readonly registeredCobHooksCount: number;
}

type WorkbenchTab = "OVERVIEW" | "QUEUE" | "AUDIT" | "CLOSURES" | "COB" | "POLICIES";
type QueueFilter = "AWAITING_APPROVAL" | "ALL" | "PROCESSED" | "REJECTED";

interface GovernanceWorkbenchProps {
  initialData: GovernanceWorkbenchState;
  initialError?: string | null;
  initialTab?: string;
}

interface FeedbackBanner {
  type: "success" | "error";
  code?: string;
  message: string;
}

function formatMinorDecimalInput(minorStr: string): string {
  try {
    const val = BigInt(minorStr);
    const sign = val < 0n ? "-" : "";
    const abs = val < 0n ? -val : val;
    const whole = abs / 100n;
    const frac = (abs % 100n).toString().padStart(2, "0");
    return `${sign}${whole}.${frac}`;
  } catch {
    return "INVALID";
  }
}

const VALID_GOV_TABS: readonly WorkbenchTab[] = [
  "OVERVIEW",
  "QUEUE",
  "AUDIT",
  "CLOSURES",
  "COB",
  "POLICIES",
];

export function GovernanceWorkbench({
  initialData,
  initialError,
  initialTab,
}: GovernanceWorkbenchProps) {
  const inFlightRef = useRef(false);
  const [isPending, startTransition] = useTransition();
  const [state, setState] = useState<GovernanceWorkbenchState>(initialData);
  const resolvedInitialTab: WorkbenchTab =
    initialTab && VALID_GOV_TABS.includes(initialTab as WorkbenchTab)
      ? (initialTab as WorkbenchTab)
      : "OVERVIEW";
  const [activeTab, setActiveTab] = useState<WorkbenchTab>(resolvedInitialTab);
  useSyncAppSubMenu(activeTab, setActiveTab);
  const [feedback, setFeedback] = useState<FeedbackBanner | null>(
    initialError ? { type: "error", message: initialError } : null
  );

  // Queue state
  const [queueFilter, setQueueFilter] =
    useState<QueueFilter>("AWAITING_APPROVAL");
  const [expandedCommandId, setExpandedCommandId] = useState<string | null>(
    null
  );
  const [rejectTargetId, setRejectTargetId] = useState<string | null>(null);
  const [rejectReason, setRejectReason] = useState(
    "Insufficient supporting documentation"
  );

  // GL Closure form state
  const [closureOfficeId, setClosureOfficeId] = useState<string>(
    initialData.officeId
  );
  const [closureDate, setClosureDate] = useState<string>(initialData.cobDate);
  const [closureComments, setClosureComments] = useState<string>(
    "Period-end accounting lock"
  );

  // COB last run summary
  const [lastCobRun, setLastCobRun] = useState<{
    commandId: string;
    previousBusinessDate: string;
    newBusinessDate: string;
    newCobDate: string;
    newDateEpoch: number;
    hookResults: Array<{
      hookName: string;
      processedCount: number;
      skippedCount: number;
      journalsPosted: number;
    }>;
  } | null>(null);

  // Policy matrix state
  const [policySearch, setPolicySearch] = useState("");
  const [policyDomainFilter, setPolicyDomainFilter] = useState<string>("ALL");
  const [editingPolicyKey, setEditingPolicyKey] = useState<string | null>(null);
  const [editPolicyMode, setEditPolicyMode] =
    useState<MakerCheckerConfigDto["policyMode"]>("THRESHOLD_GATED");
  const [editThresholdDecimal, setEditThresholdDecimal] = useState("5000.00");

  const reloadWorkbench = () => {
    startTransition(async () => {
      try {
        const res = await getGovernanceWorkbenchDataAction();
        if (res.ok) {
          setState(res.data as GovernanceWorkbenchState);
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error while refreshing workbench: ${err.message}`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      }
    });
  };

  const filteredCommands = useMemo(() => {
    if (queueFilter === "ALL") return state.commands;
    return state.commands.filter((c) => c.status === queueFilter);
  }, [state.commands, queueFilter]);

  const selectedCommand = useMemo(() => {
    if (expandedCommandId) {
      const match = filteredCommands.find(
        (c) => c.commandId === expandedCommandId
      );
      if (match) return match;
    }
    return filteredCommands[0] ?? null;
  }, [filteredCommands, expandedCommandId]);

  const policyDomains = useMemo(() => {
    const set = new Set<string>();
    for (const p of state.policies) {
      set.add(p.domain);
    }
    return Array.from(set);
  }, [state.policies]);

  const filteredPolicies = useMemo(() => {
    const q = policySearch.trim().toLowerCase();
    return state.policies.filter((p) => {
      if (policyDomainFilter !== "ALL" && p.domain !== policyDomainFilter) {
        return false;
      }
      if (!q) return true;
      return (
        p.commandKey.toLowerCase().includes(q) ||
        p.domain.toLowerCase().includes(q) ||
        p.policyMode.toLowerCase().includes(q)
      );
    });
  }, [state.policies, policySearch, policyDomainFilter]);

  const handleApprove = (commandId: string) => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await approveCommandAction(commandId);
        if (res.ok) {
          setFeedback({
            type: "success",
            message: `Approved & atomically executed ${res.data.commandId} (${res.data.status}). Audit hash-chain extended.`,
          });
          reloadWorkbench();
        } else {
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  const handleConfirmReject = (commandId: string) => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await rejectCommandAction(commandId, rejectReason);
        if (res.ok) {
          setRejectTargetId(null);
          setFeedback({
            type: "success",
            message: `Rejected command ${res.data.commandId}. Audit hash-chain extended.`,
          });
          reloadWorkbench();
        } else {
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  const handleVerifyChain = () => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await verifyAuditHashChainAction();
        if (res.ok) {
          const v = res.data;
          setState((prev) => ({
            ...prev,
            auditVerification: v,
          }));
          setFeedback(
            v.valid
              ? {
                  type: "success",
                  message: `SHA-256 hash chain verified across ${v.totalEntries} entries (head seq #${v.headAuditSeq}, hash ${v.headEntryHash.slice(0, 12)}...).`,
                }
              : {
                  type: "error",
                  code: "AUDIT_CHAIN_TAMPERED",
                  message:
                    v.brokenReason ??
                    `Hash chain broken at seq #${v.brokenAtSeq}.`,
                }
          );
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error verifying audit chain: ${err.message}`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  const handleCreateClosure = (e: React.FormEvent) => {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await createGlClosureAction({
          officeId: closureOfficeId,
          closingDate: closureDate,
          comments: closureComments,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          setFeedback({
            type: "success",
            message:
              res.data.status === "AWAITING_APPROVAL"
                ? `GL Closure command ${res.data.commandId} staged as AWAITING_APPROVAL (4-eyes required). Switch to Checker to approve.`
                : `GL Closure ${res.data.result?.closureId} created through ${res.data.result?.latestClosingDate}.`,
          });
          reloadWorkbench();
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  const handleDeleteClosure = (officeId: string, closingDate: string) => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await deleteGlClosureAction({
          officeId,
          closingDate,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          setFeedback({
            type: "success",
            message:
              res.data.status === "AWAITING_APPROVAL"
                ? `GL Closure reopen command ${res.data.commandId} staged as AWAITING_APPROVAL (4-eyes required). Switch to Checker to approve.`
                : `GL Closure ${officeId}__${closingDate} reopened; latest pointer rolled back to ${res.data.result?.newLatestClosingDate ?? "NONE"}.`,
          });
          reloadWorkbench();
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  const handleAdvanceBusinessDay = () => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await advanceBusinessDayAction({
          expectedBusinessDate: state.businessDate,
        });
        if (res.ok) {
          setLastCobRun(res.data);
          setClosureDate(res.data.newCobDate);
          setFeedback({
            type: "success",
            message: `COB completed (${res.data.commandId}): Business Date advanced ${res.data.previousBusinessDate} -> ${res.data.newBusinessDate} (Epoch Day ${res.data.newDateEpoch}).`,
          });
          reloadWorkbench();
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  const handleSeedPolicies = () => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await seedMakerCheckerConfigsAction();
        if (res.ok) {
          setFeedback({
            type: "success",
            message: `50-key Maker-Checker matrix ready (${res.data.seededCount} newly seeded, ${res.data.existingCount} existing).`,
          });
          reloadWorkbench();
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  const startEditPolicy = (policy: MakerCheckerConfigDto) => {
    setEditingPolicyKey(policy.commandKey);
    setEditPolicyMode(policy.policyMode);
    setEditThresholdDecimal(formatMinorDecimalInput(policy.thresholdMinor));
  };

  const handleSavePolicy = (policy: MakerCheckerConfigDto) => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await updateMakerCheckerConfigAction({
          commandKey: policy.commandKey,
          policyMode: editPolicyMode,
          thresholdDecimal: editThresholdDecimal,
          thresholdAsset: policy.thresholdAsset,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          setEditingPolicyKey(null);
          setFeedback({
            type: "success",
            message:
              res.data.status === "AWAITING_APPROVAL"
                ? `Policy change ${res.data.commandId} for ${policy.commandKey} staged as AWAITING_APPROVAL (4-eyes required).`
                : `Updated policy for ${policy.commandKey}.`,
          });
          reloadWorkbench();
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  };

  return (
    <div className="min-h-screen bg-[#f8f9fa]">
      {/* Odoo 19 Control Panel */}
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          {
            label:
              activeTab === "AUDIT" ? "DPS & SKAI Audit" : "Governance & EOD",
          },
          {
            label:
              activeTab === "OVERVIEW"
                ? "Overview"
                : activeTab === "QUEUE"
                  ? "4-Eyes Queue"
                  : activeTab === "AUDIT"
                    ? "Audit Chain"
                    : activeTab === "CLOSURES"
                      ? "GL Closures"
                      : activeTab === "COB"
                        ? "COB / EOD"
                        : "Policies",
          },
        ]}
        searchValue={policySearch}
        onSearchChange={
          activeTab === "POLICIES" ? setPolicySearch : undefined
        }
        searchPlaceholder="Filter 50 command keys..."
        rightSlot={
          <div className="flex flex-wrap items-center gap-2 shrink-0">
            <button
              type="button"
              onClick={() => setActiveTab("COB")}
              className="inline-flex h-[34px] items-center gap-1.5 rounded-md border border-[#dee2e6] bg-white px-2.5 font-mono text-[11px] font-medium text-[#334155] transition-colors hover:bg-[#f1f5f9] mizan-tabular whitespace-nowrap"
              title="Open COB & EOD roll-forward controls"
            >
              <CalendarClock className="h-3.5 w-3.5 text-[#0f4c3a]" aria-hidden="true" />
              <span>COB {state.businessDate}</span>
              <StatusBadge status={state.dayStatus} />
            </button>
            <button
              type="button"
              onClick={handleVerifyChain}
              disabled={isPending}
              className="inline-flex h-[34px] items-center gap-1.5 rounded-md bg-[#0f4c3a] px-3.5 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:opacity-50 whitespace-nowrap"
            >
              <ShieldCheck className="h-3.5 w-3.5" aria-hidden="true" />
              Verify Audit Chain
            </button>
          </div>
        }
      />

      <div className="mx-auto max-w-[1600px] space-y-4 px-4 py-4">
        {/* Feedback Banner */}
        {feedback && (
          <div
            role={feedback.type === "error" ? "alert" : "status"}
            className={`flex items-start justify-between gap-3 rounded-lg border px-4 py-3 text-xs ${
              feedback.type === "error"
                ? "border-red-200 bg-red-50 text-red-900"
                : "border-[#0f4c3a]/25 bg-[#e6f0ec] text-[#0f4c3a]"
            }`}
          >
            <div className="flex items-start gap-2.5">
              {feedback.type === "error" ? (
                <AlertTriangle
                  className="mt-0.5 h-4 w-4 shrink-0 text-red-600"
                  aria-hidden="true"
                />
              ) : (
                <CheckCircle2
                  className="mt-0.5 h-4 w-4 shrink-0 text-[#0f4c3a]"
                  aria-hidden="true"
                />
              )}
              <div className="space-y-0.5">
                {feedback.code && (
                  <span className="mr-2 font-mono font-semibold">
                    [{feedback.code}]
                  </span>
                )}
                <span>{feedback.message}</span>
              </div>
            </div>
            <button
              type="button"
              onClick={() => setFeedback(null)}
              aria-label="Dismiss notification"
              className="text-[#334155] hover:text-[#0f172a]"
            >
              <X className="h-3.5 w-3.5" aria-hidden="true" />
            </button>
          </div>
        )}

        {/* 6-Tab Navigation Bar (mobile/tablet only; desktop uses Odoo 19 top bar) */}
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[#dee2e6] lg:hidden">
          <div
            role="tablist"
            aria-label="Governance Workbench Tabs"
            className="flex w-full flex-wrap items-center gap-1 sm:w-auto"
          >
            {(
              [
                { id: "OVERVIEW", label: "Overview" },
                { id: "QUEUE", label: `Approval Queue (${state.pendingCount})` },
                { id: "AUDIT", label: `Audit Verifier (${state.auditLogs.length})` },
                {
                  id: "CLOSURES",
                  label: `GL Closures (${state.closures.filter((c) => c.active).length})`,
                },
                { id: "COB", label: "Business Date COB" },
                { id: "POLICIES", label: "Policy Matrix (50)" },
              ] as const
            ).map((tab) => {
              const active = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  role="tab"
                  aria-selected={active}
                  onClick={() => setActiveTab(tab.id)}
                  className={`border-b-2 px-3 py-2 text-xs font-semibold transition-colors whitespace-nowrap ${
                    active
                      ? "border-[#0f4c3a] text-[#0f4c3a]"
                      : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
                  }`}
                >
                  {tab.label}
                </button>
              );
            })}
          </div>
        </div>

        {/* OVERVIEW LANDING TAB */}
        {activeTab === "OVERVIEW" && (
          <div className="space-y-4">
            <section className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <p className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Awaiting 4-Eyes Approval
                </p>
                <p className="mt-1.5 font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {state.pendingCount}
                </p>
                <p className="mt-0.5 text-[11px] text-[#5b646c]">
                  {state.commands.length} total commands in epoch
                </p>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <p className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Audit Hash Chain
                </p>
                <div className="mt-1.5 flex items-center gap-2">
                  <StatusBadge
                    status={state.auditVerification.valid ? "PASS" : "FAILED"}
                    label={state.auditVerification.valid ? "VALID" : "BROKEN"}
                  />
                </div>
                <p className="mt-1 font-mono text-[11px] text-[#5b646c] mizan-tabular">
                  Seq #{state.auditVerification.headAuditSeq} ·{" "}
                  {state.auditVerification.headEntryHash.slice(0, 10)}
                </p>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <p className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Latest GL Closure ({state.officeId})
                </p>
                <p className="mt-1.5 font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {state.latestByOffice[state.officeId]?.latestClosingDate ?? "NONE"}
                </p>
                <p className="mt-0.5 text-[11px] text-[#5b646c]">
                  {state.closures.filter((c) => c.officeId === state.officeId && c.active).length} active period lock(s)
                </p>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <p className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Business Date / COB
                </p>
                <p className="mt-1.5 font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {state.businessDate}
                </p>
                <p className="mt-0.5 font-mono text-[11px] text-[#5b646c] mizan-tabular">
                  Prior COB {state.cobDate} · {state.persistedPolicyCount}/50 policies
                </p>
              </div>
            </section>

            <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
                <div className="flex items-center justify-between border-b border-[#e9ecef] pb-3">
                  <div>
                    <h2 className="text-sm font-bold text-[#0f172a]">Komite 4-Eyes &amp; Cryptographic Audit</h2>
                    <p className="text-xs text-[#5b646c]">
                      Segregation of Duties status &amp; SHA-256 chain summary ({state.officeId})
                    </p>
                  </div>
                  <StatusBadge status={state.dayStatus} />
                </div>
                <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3 text-xs">
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[#5b646c]">Audit Log Entries</div>
                    <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                      {state.auditLogs.length}
                    </div>
                  </div>
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[#5b646c]">Active Closures</div>
                    <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                      {state.closures.filter((c) => c.active).length}
                    </div>
                  </div>
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[#5b646c]">Day Epoch</div>
                    <div className="mt-0.5 font-mono text-lg font-bold text-[#0f4c3a] mizan-tabular">
                      Day {state.dateEpoch}
                    </div>
                  </div>
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
                <div className="border-b border-[#e9ecef] pb-3">
                  <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                  <p className="text-xs text-[#5b646c]">Jump into approvals, audit verification, COB, or policies</p>
                </div>
                <div className="mt-3 space-y-2">
                  {[
                    { tab: "QUEUE" as WorkbenchTab, title: "4-Eyes Approval Queue", desc: `${state.pendingCount} command(s) awaiting checker`, icon: ShieldAlert },
                    { tab: "AUDIT" as WorkbenchTab, title: "Audit Hash Chain", desc: `Verify ${state.auditLogs.length} immutable SHA-256 entry(ies)`, icon: ShieldCheck },
                    { tab: "COB" as WorkbenchTab, title: "COB / EOD Control", desc: `Advance business date (${state.businessDate})`, icon: CalendarClock },
                    { tab: "CLOSURES" as WorkbenchTab, title: "GL Period Closures", desc: "Lock closed accounting dates per branch", icon: Lock },
                    { tab: "POLICIES" as WorkbenchTab, title: "Maker-Checker Policies", desc: `${state.persistedPolicyCount}/50 command policy rules`, icon: Sliders },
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

            <div className="rounded-lg border border-[#dee2e6] bg-white">
              <div className="flex items-center justify-between border-b border-[#e9ecef] px-5 py-3">
                <h2 className="text-sm font-bold text-[#0f172a]">Recent Commands</h2>
                <button
                  type="button"
                  onClick={() => setActiveTab("QUEUE")}
                  className="text-xs font-semibold text-[#0f4c3a] hover:underline"
                >
                  Open 4-Eyes Queue →
                </button>
              </div>
              {state.commands.length === 0 ? (
                <div className="px-5 py-6 text-center text-xs text-[#5b646c]">No commands submitted yet.</div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full text-left text-xs">
                    <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                      <tr>
                        <th className="px-4 py-2">Command ID</th>
                        <th className="px-4 py-2">Action</th>
                        <th className="px-4 py-2">Maker</th>
                        <th className="px-4 py-2">Date</th>
                        <th className="px-4 py-2">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#f1f3f5]">
                      {state.commands.slice(0, 5).map((cmd) => (
                        <tr
                          key={cmd.commandId}
                          onClick={() => {
                            setQueueFilter("ALL");
                            setExpandedCommandId(cmd.commandId);
                            setActiveTab("QUEUE");
                          }}
                          className="cursor-pointer hover:bg-[#e6f4f1]/40"
                        >
                          <td className="px-4 py-2 font-mono font-bold text-[#0f4c3a]">{cmd.commandId}</td>
                          <td className="px-4 py-2 font-mono text-[10.5px] text-[#212529]">{cmd.commandKey}</td>
                          <td className="px-4 py-2 font-mono text-[#5b646c]">{cmd.makerId}</td>
                          <td className="px-4 py-2 font-mono text-[#5b646c]">{cmd.businessDate}</td>
                          <td className="px-4 py-2"><StatusBadge status={cmd.status} /></td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          </div>
        )}

        {/* ================================================================= */}
        {/* TAB 1: MAKER-CHECKER APPROVAL QUEUE (Archetype 2D Split-Pane)     */}
        {/* ================================================================= */}
        {activeTab === "QUEUE" && (
          <div className="space-y-3">
            {/* Desktop + Mobile Queue Filter Pills */}
            <div className="flex flex-wrap items-center justify-between gap-2 rounded-lg border border-[#dee2e6] bg-white px-4 py-2">
              <span className="text-xs font-semibold text-[#495057]">
                Filter Commands ({filteredCommands.length} / {state.commands.length})
              </span>
              <div className="flex flex-wrap items-center gap-1.5 text-xs">
                {(
                  ["AWAITING_APPROVAL", "ALL", "PROCESSED", "REJECTED"] as const
                ).map((f) => (
                  <button
                    key={f}
                    type="button"
                    onClick={() => setQueueFilter(f)}
                    className={`rounded-md border px-2.5 py-1 font-mono text-[11px] font-medium transition-colors ${
                      queueFilter === f
                        ? "border-[#0f4c3a] bg-[#0f4c3a] text-white"
                        : "border-[#dee2e6] bg-white text-[#334155] hover:bg-[#f1f5f9]"
                    }`}
                  >
                    {f === "AWAITING_APPROVAL" ? "Pending" : f}
                  </button>
                ))}
              </div>
            </div>
            <section
            role="tabpanel"
            aria-label="Maker-Checker Approval Queue"
            className="grid grid-cols-1 gap-4 lg:grid-cols-[1.7fr_1fr]"
          >
            {/* Left Pane (~63%): Selectable Queue */}
            <div className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white">
              {filteredCommands.length === 0 ? (
                <div className="px-6 py-12 text-center">
                  <p className="text-sm font-semibold text-[#0f172a]">
                    {queueFilter === "AWAITING_APPROVAL"
                      ? "No Commands Awaiting 4-Eyes Approval"
                      : "No Matching Commands"}
                  </p>
                  <p className="mt-1 text-xs text-[#334155]">
                    Threshold-gated manual journals (&ge; $5,000.00), GL
                    closures, and policy changes stage here automatically for
                    Checker review.
                  </p>
                </div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full table-fixed border-collapse text-left text-xs">
                    <thead className="bg-[#f8f9fa]">
                      <tr className="h-[40px] border-b border-[#dee2e6] text-[10.5px] font-semibold uppercase tracking-wider text-[#334155]">
                        <th className="w-[38%] px-2.5">Command</th>
                        <th className="w-[22%] px-2">Status</th>
                        <th className="w-[20%] px-2">Maker</th>
                        <th className="w-[20%] px-2.5 text-right">Amount</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#dee2e6]">
                      {filteredCommands.map((cmd) => {
                        const isSelected =
                          selectedCommand?.commandId === cmd.commandId;
                        const formattedAmt =
                          cmd.amountMinor !== null
                            ? formatMinor(
                                BigInt(cmd.amountMinor),
                                cmd.assetCode ?? "USD"
                              )
                            : null;

                        return (
                          <tr
                            key={cmd.commandId}
                            onClick={() => setExpandedCommandId(cmd.commandId)}
                            className={`h-[48px] cursor-pointer transition-colors ${
                              isSelected
                                ? "bg-[#e6f0ec]/55 hover:bg-[#e6f0ec]/75"
                                : "hover:bg-[#f1f5f9]"
                            }`}
                          >
                            <td
                              className={`px-2.5 py-2 ${
                                isSelected
                                  ? "border-l-4 border-l-[#0f4c3a]"
                                  : "border-l-4 border-l-transparent"
                              }`}
                            >
                              <div className="flex items-center gap-1 font-mono text-[11px] font-semibold text-[#0f172a]">
                                {isSelected ? (
                                  <ChevronDown className="h-3.5 w-3.5 shrink-0 text-[#0f4c3a]" />
                                ) : (
                                  <ChevronRight className="h-3.5 w-3.5 shrink-0 text-[#64748b]" />
                                )}
                                <span className="truncate">{cmd.commandId}</span>
                              </div>
                              <div className="mt-0.5 truncate pl-4 font-mono text-[10.5px] font-medium text-[#5b646c]" title={cmd.commandKey}>
                                {cmd.commandKey}
                              </div>
                            </td>
                            <td className="px-2 py-2 whitespace-nowrap">
                              <StatusBadge status={cmd.status} />
                            </td>
                            <td className="px-2 py-2 font-mono text-[10.5px] text-[#334155] mizan-tabular">
                              <div className="truncate">
                                {cmd.makerId}
                                {cmd.checkerId ? ` → ${cmd.checkerId}` : ""}
                              </div>
                              <div className="truncate text-[#64748b]">
                                {cmd.officeId} · {cmd.businessDate}
                              </div>
                            </td>
                            <td className="px-2.5 py-2 text-right font-mono text-[11.5px] font-semibold text-[#0f172a] mizan-tabular whitespace-nowrap">
                              {formattedAmt ? (
                                <div className="inline-flex items-center justify-end gap-1">
                                  <span>{formattedAmt}</span>
                                </div>
                              ) : (
                                <span className="text-[#94a3b8]">—</span>
                              )}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>

            {/* Right Pane (~37%): Sticky Detail / Diff & Approve/Reject Sheet */}
            <aside className="o_form_sheet lg:sticky lg:top-[118px] lg:self-start space-y-4">
              {!selectedCommand ? (
                <div className="py-10 text-center text-xs text-[#334155]">
                  Select a command from the queue to inspect its details and
                  execute 4-eyes approval or rejection.
                </div>
              ) : (
                <>
                  <div className="flex flex-wrap items-start justify-between gap-2 border-b border-[#dee2e6] pb-3">
                    <div className="min-w-0">
                      <p className="font-mono text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                        4-Eyes Detail Sheet
                      </p>
                      <h2 className="mt-0.5 break-all font-mono text-sm font-bold text-[#0f172a]">
                        {selectedCommand.commandId}
                      </h2>
                      <p className="font-mono text-xs font-semibold text-[#0a5c56]">
                        {selectedCommand.commandKey}
                      </p>
                    </div>
                    <StatusBadge status={selectedCommand.status} />
                  </div>

                  {/* Metadata Grid */}
                  <dl className="grid grid-cols-2 gap-x-3 gap-y-2 rounded-md border border-[#dee2e6] bg-[#f8f9fa] p-3 text-xs">
                    <div>
                      <dt className="text-[11px] font-medium text-[#5b646c]">Maker</dt>
                      <dd className="font-mono font-semibold text-[#0f172a]">
                        {selectedCommand.makerId}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] font-medium text-[#5b646c]">Checker</dt>
                      <dd className="font-mono font-semibold text-[#0f172a]">
                        {selectedCommand.checkerId ?? "—"}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] font-medium text-[#5b646c]">Office / Date</dt>
                      <dd className="font-mono text-[#0f172a] mizan-tabular">
                        {selectedCommand.officeId} · {selectedCommand.businessDate}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] font-medium text-[#5b646c]">Amount</dt>
                      <dd className="font-mono font-semibold text-[#0f172a] mizan-tabular">
                        {selectedCommand.amountMinor !== null ? (
                          <span className="inline-flex items-center gap-1.5">
                            <span>
                              {formatMinor(
                                BigInt(selectedCommand.amountMinor),
                                selectedCommand.assetCode ?? "USD"
                              )}
                            </span>
                            <AssetUnitBadge
                              assetCode={selectedCommand.assetCode ?? "USD"}
                            />
                          </span>
                        ) : (
                          "—"
                        )}
                      </dd>
                    </div>
                  </dl>

                  {selectedCommand.rejectionReason && (
                    <div className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-xs text-red-900">
                      <strong>Rejected:</strong>{" "}
                      {selectedCommand.rejectionReason}
                    </div>
                  )}

                  {/* Approve / Reject Actions ABOVE Raw Technical Payload */}
                  {selectedCommand.status === "AWAITING_APPROVAL" && (
                    <div className="space-y-2.5 border-t border-[#dee2e6] pt-3">
                      {selectedCommand.makerId === state.actorId && (
                        <div className="rounded-md border border-amber-200 bg-amber-50 px-3 py-2 text-[11px] font-medium text-amber-900">
                          4-Eyes Separation of Duties: You cannot approve your own
                          command. Switch to a Checker role to approve.
                        </div>
                      )}
                      <div className="flex flex-wrap items-center gap-2">
                        <button
                          type="button"
                          onClick={() =>
                            handleApprove(selectedCommand.commandId)
                          }
                          disabled={
                            isPending || selectedCommand.makerId === state.actorId
                          }
                          title={
                            selectedCommand.makerId === state.actorId
                              ? "Switch to a Checker actor in the top-right user menu to approve"
                              : "Approve and execute command"
                          }
                          className="inline-flex flex-1 items-center justify-center gap-1.5 rounded-md bg-[#0f4c3a] px-3.5 py-2 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:cursor-not-allowed disabled:opacity-50"
                        >
                          <Check className="h-3.5 w-3.5" aria-hidden="true" />
                          Approve
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setRejectReason(
                              "Insufficient supporting documentation"
                            );
                            setRejectTargetId(selectedCommand.commandId);
                          }}
                          disabled={isPending}
                          className="inline-flex flex-1 items-center justify-center gap-1.5 rounded-md border border-[#dee2e6] bg-white px-3.5 py-2 text-xs font-semibold text-[#334155] transition-colors hover:bg-[#f1f5f9] disabled:opacity-50"
                        >
                          <XCircle
                            className="h-3.5 w-3.5"
                            aria-hidden="true"
                          />
                          Reject
                        </button>
                      </div>

                      {rejectTargetId === selectedCommand.commandId && (
                        <div className="space-y-2.5 rounded-md border border-red-200 bg-red-50/70 p-3">
                          <label
                            htmlFor={`reject-reason-${selectedCommand.commandId}`}
                            className="block text-xs font-semibold text-red-900"
                          >
                            Rejection Reason
                          </label>
                          <input
                            id={`reject-reason-${selectedCommand.commandId}`}
                            type="text"
                            value={rejectReason}
                            onChange={(e) => setRejectReason(e.target.value)}
                            className="h-8 w-full rounded border border-red-300 bg-white px-2.5 text-xs text-[#0f172a]"
                          />
                          <div className="flex items-center gap-2">
                            <button
                              type="button"
                              onClick={() =>
                                handleConfirmReject(selectedCommand.commandId)
                              }
                              disabled={isPending}
                              className="rounded-md bg-red-700 px-3 py-1.5 text-xs font-semibold text-white hover:bg-red-800 disabled:opacity-50"
                            >
                              Confirm Reject
                            </button>
                            <button
                              type="button"
                              onClick={() => setRejectTargetId(null)}
                              className="rounded-md border border-[#dee2e6] bg-white px-3 py-1.5 text-xs font-medium text-[#334155]"
                            >
                              Cancel
                            </button>
                          </div>
                        </div>
                      )}
                    </div>
                  )}
                  <details className="rounded-md border border-[#dee2e6] bg-[#f8f9fa]">
                    <summary className="cursor-pointer px-3 py-2 text-[11px] font-semibold uppercase tracking-wider text-[#495057] hover:text-[#0f172a]">
                      Technical Payload &amp; Cryptographic Hash
                    </summary>
                    <div className="space-y-2 border-t border-[#dee2e6] p-3 text-[11px]">
                      <div>
                        <span className="font-medium text-[#5b646c]">Idempotency Key: </span>
                        <span className="break-all font-mono text-[#0f172a]">{selectedCommand.idempotencyKey}</span>
                      </div>
                      <div>
                        <span className="font-medium text-[#5b646c]">Payload SHA-256: </span>
                        <span className="break-all font-mono text-[#334155]">{selectedCommand.payloadSha256}</span>
                      </div>
                      <pre className="max-h-52 overflow-auto rounded border border-[#dee2e6] bg-white p-2.5 font-mono text-[10.5px] leading-relaxed text-[#0f172a]">
                        {(() => {
                          try {
                            return JSON.stringify(JSON.parse(selectedCommand.payloadJson), null, 2);
                          } catch {
                            return selectedCommand.payloadJson;
                          }
                        })()}
                      </pre>
                    </div>
                  </details>
                </>
              )}
            </aside>
          </section>
          </div>
        )}

      {/* ================================================================= */}
      {/* TAB 2: AUDIT HASH-CHAIN VERIFIER                                  */}
      {/* ================================================================= */}
      {activeTab === "AUDIT" && (
        <section
          role="tabpanel"
          aria-label="Audit Hash-Chain Verifier"
          className="space-y-4"
        >
          <div className="o_form_sheet flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
            <div className="flex items-start gap-3">
              {state.auditVerification.valid ? (
                <ShieldCheck
                  className="mt-0.5 h-5 w-5 shrink-0 text-[#0f4c3a]"
                  aria-hidden="true"
                />
              ) : (
                <ShieldAlert
                  className="mt-0.5 h-5 w-5 shrink-0 text-red-600"
                  aria-hidden="true"
                />
              )}
              <div>
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  {state.auditVerification.valid
                    ? "Cryptographic SHA-256 Hash Chain Intact"
                    : "Audit Chain Integrity Failure Detected"}
                </h2>
                <p className="mt-0.5 font-mono text-xs text-[#334155] mizan-tabular">
                  Verified {state.auditVerification.totalEntries} append-only
                  record(s) · Head Seq #{state.auditVerification.headAuditSeq} ·
                  Head Hash {state.auditVerification.headEntryHash.slice(0, 20)}
                  {state.auditVerification.headEntryHash.length > 20 ? "..." : ""}
                </p>
                {state.auditVerification.brokenReason && (
                  <p className="mt-1 text-xs font-medium text-red-700">
                    {state.auditVerification.brokenReason}
                  </p>
                )}
              </div>
            </div>
            <button
              type="button"
              onClick={handleVerifyChain}
              disabled={isPending}
              className="inline-flex items-center gap-1.5 rounded-md bg-[#0f4c3a] px-3.5 py-2 text-xs font-semibold text-white hover:bg-[#0a3629] disabled:opacity-50 shrink-0"
            >
              <ShieldCheck className="h-3.5 w-3.5" aria-hidden="true" />
              Recompute SHA-256 Chain
            </button>
          </div>

          <div className="overflow-x-auto rounded-lg border border-[#dee2e6] bg-white">
            <table className="w-full border-collapse text-left text-xs">
              <thead className="sticky top-0 z-10 bg-[#f8f9fa]">
                <tr className="h-[40px] border-b border-[#dee2e6] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <th className="px-3">Seq</th>
                  <th className="px-3">Command &amp; Action</th>
                  <th className="px-3">Event</th>
                  <th className="px-3">Maker / Checker</th>
                  <th className="px-3">Prev Hash</th>
                  <th className="px-3">Entry SHA-256</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#dee2e6]">
                {state.auditLogs.length === 0 ? (
                  <tr>
                    <td
                      colSpan={6}
                      className="px-4 py-8 text-center text-xs text-[#334155]"
                    >
                      No audit log entries recorded in epoch {state.epochId}{" "}
                      yet.
                    </td>
                  </tr>
                ) : (
                  state.auditLogs.map((log) => (
                    <tr
                      key={`${log.auditSeq}_${log.auditId}`}
                      className="h-[40px] hover:bg-[#f1f5f9]"
                    >
                      <td className="px-3 py-1.5 font-mono font-semibold text-[#0f172a] mizan-tabular">
                        #{log.auditSeq}
                      </td>
                      <td className="px-3 py-1.5 font-mono">
                        <div className="font-semibold text-[#0f172a]">
                          {log.commandKey}
                        </div>
                        <div className="text-[11px] text-[#334155]">
                          {log.commandId} · {log.businessDate}
                        </div>
                      </td>
                      <td className="px-3 py-1.5">
                        <StatusBadge status={log.eventType} />
                      </td>
                      <td className="px-3 py-1.5 font-mono text-[11px] text-[#334155]">
                        {log.makerId}
                        {log.checkerId ? ` -> ${log.checkerId}` : ""}
                      </td>
                      <td className="px-3 py-1.5 font-mono text-[11px] text-[#334155]">
                        {log.prevHash === "GENESIS"
                          ? "GENESIS"
                          : `${log.prevHash.slice(0, 12)}...`}
                      </td>
                      <td className="px-3 py-1.5 font-mono text-[11px] font-medium text-[#0a5c56]">
                        {log.entryHash.slice(0, 12)}...
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {/* ================================================================= */}
      {/* TAB 3: GL CLOSURES                                                */}
      {/* ================================================================= */}
      {activeTab === "CLOSURES" && (
        <section
          role="tabpanel"
          aria-label="GL Period Closures"
          className="grid grid-cols-1 gap-6 lg:grid-cols-3"
        >
          {/* Left: Create GL Closure Form */}
          <form
            onSubmit={handleCreateClosure}
            className="o_form_sheet space-y-4"
          >
            <div className="border-b border-[#dee2e6] pb-3">
              <h2 className="text-sm font-semibold text-[#0f172a]">
                Create GL Period Closure
              </h2>
              <p className="mt-0.5 text-xs text-[#334155]">
                Blocks all journal postings on or before the closing date
                (enforced atomically with 4-eyes approval).
              </p>
            </div>

            <div>
              <label
                htmlFor="closure-office-select"
                className="block text-xs font-medium text-[#334155]"
              >
                Office
              </label>
              <select
                id="closure-office-select"
                value={closureOfficeId}
                onChange={(e) => setClosureOfficeId(e.target.value)}
                className="mt-1 h-9 w-full rounded-md border border-[#ced4da] bg-white px-2.5 font-mono text-xs text-[#0f172a]"
              >
                {DEMO_OFFICE_LIST.map((o) => (
                  <option key={o.id} value={o.id}>
                    {o.id} — {o.name}
                  </option>
                ))}
              </select>
            </div>

            <div>
              <label
                htmlFor="closure-date-input"
                className="block text-xs font-medium text-[#334155]"
              >
                Closing Date (&le; {state.businessDate})
              </label>
              <input
                id="closure-date-input"
                type="date"
                value={closureDate}
                max={state.businessDate}
                onChange={(e) => setClosureDate(e.target.value)}
                required
                className="mt-1 h-9 w-full rounded-md border border-[#ced4da] bg-white px-2.5 font-mono text-xs text-[#0f172a]"
              />
            </div>

            <div>
              <label
                htmlFor="closure-comments-input"
                className="block text-xs font-medium text-[#334155]"
              >
                Comments
              </label>
              <input
                id="closure-comments-input"
                type="text"
                value={closureComments}
                onChange={(e) => setClosureComments(e.target.value)}
                placeholder="e.g. Prior-day COB lock"
                className="mt-1 h-9 w-full rounded-md border border-[#ced4da] bg-white px-2.5 text-xs text-[#0f172a]"
              />
            </div>

            <button
              type="submit"
              disabled={isPending}
              className="inline-flex w-full items-center justify-center gap-1.5 rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-semibold text-white hover:bg-[#0a3629] disabled:opacity-50"
            >
              <Lock className="h-3.5 w-3.5" aria-hidden="true" />
              Stage GL Closure
            </button>
          </form>

          {/* Right 2 cols: Closure Ledger & Latest Pointers */}
          <div className="space-y-4 lg:col-span-2">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
              {DEMO_OFFICE_LIST.map((office) => {
                const sentinel = state.latestByOffice[office.id];
                return (
                  <div
                    key={office.id}
                    className="rounded-lg border border-[#dee2e6] bg-white px-3.5 py-3"
                  >
                    <div className="font-mono text-[11px] text-[#334155]">
                      {office.id}__LATEST
                    </div>
                    <div className="mt-1 font-mono text-sm font-semibold text-[#0f172a] mizan-tabular">
                      {sentinel?.latestClosingDate ?? "OPEN (No Lock)"}
                    </div>
                  </div>
                );
              })}
            </div>

            <div className="overflow-x-auto rounded-lg border border-[#dee2e6] bg-white">
              <table className="w-full border-collapse text-left text-xs">
                <thead className="sticky top-0 z-10 bg-[#f8f9fa]">
                  <tr className="h-[40px] border-b border-[#dee2e6] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                    <th className="px-3.5">Office</th>
                    <th className="px-3.5">Closing Date</th>
                    <th className="px-3.5">Status</th>
                    <th className="px-3.5">Comments</th>
                    <th className="px-3.5 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {state.closures.length === 0 ? (
                    <tr>
                      <td
                        colSpan={5}
                        className="px-4 py-8 text-center text-xs text-[#334155]"
                      >
                        No GL Closures recorded in epoch {state.epochId}.
                      </td>
                    </tr>
                  ) : (
                    state.closures.map((c) => {
                      const isLatest =
                        c.active &&
                        state.latestByOffice[c.officeId]?.latestClosingDate ===
                          c.closingDate;
                      return (
                        <tr
                          key={c.closureId}
                          className="h-[40px] hover:bg-[#f1f5f9]"
                        >
                          <td className="px-3.5 font-mono font-semibold text-[#0f172a]">
                            {c.officeId}
                          </td>
                          <td className="px-3.5 font-mono text-[#0f172a] mizan-tabular">
                            {c.closingDate}
                          </td>
                          <td className="px-3.5">
                            <StatusBadge
                              status={c.active ? "LOCKED" : "OPEN"}
                              label={
                                c.active
                                  ? isLatest
                                    ? "ACTIVE (LATEST)"
                                    : "ACTIVE"
                                  : "REOPENED"
                              }
                            />
                          </td>
                          <td className="px-3.5 text-[#334155]">
                            {c.comments ?? "—"}
                          </td>
                          <td className="px-3.5 text-right">
                            {c.active && (
                              <button
                                type="button"
                                onClick={() =>
                                  handleDeleteClosure(c.officeId, c.closingDate)
                                }
                                disabled={isPending}
                                className="inline-flex items-center gap-1 rounded-md border border-[#dee2e6] bg-white px-2.5 py-1 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9] disabled:opacity-50"
                              >
                                <Unlock
                                  className="h-3 w-3"
                                  aria-hidden="true"
                                />
                                Delete Closure
                              </button>
                            )}
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </section>
      )}

      {/* ================================================================= */}
      {/* TAB 4: BUSINESS DATE COB RUNNER                                   */}
      {/* ================================================================= */}
      {activeTab === "COB" && (
        <section
          role="tabpanel"
          aria-label="Business Date COB Runner"
          className="space-y-5"
        >
          <div className="o_form_sheet">
            <div className="flex flex-col justify-between gap-4 border-b border-[#dee2e6] pb-4 sm:flex-row sm:items-center">
              <div className="space-y-1">
                <div className="flex items-center gap-2">
                  <CalendarClock
                    className="h-4 w-4 text-[#0f4c3a]"
                    aria-hidden="true"
                  />
                  <h2 className="text-sm font-semibold text-[#0f172a]">
                    Non-Nested 3-Step Close-of-Business Engine
                  </h2>
                </div>
                <p className="text-xs text-[#334155]">
                  Direct Multi-Transaction Orchestrator (
                  <span className="font-mono">BUSINESS_DATE:ADVANCE</span>) with
                  atomic CAS lock, bounded per-contract EOD hooks, and automatic
                  recovery rollback.
                </p>
              </div>
              <button
                type="button"
                onClick={handleAdvanceBusinessDay}
                disabled={isPending || state.dayStatus !== "OPEN"}
                className="inline-flex items-center gap-1.5 rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-semibold text-white hover:bg-[#0a3629] disabled:opacity-50 shrink-0"
              >
                <Play className="h-3.5 w-3.5" aria-hidden="true" />
                Advance Business Date (+1 Day)
              </button>
            </div>

            <div className="mt-4 grid grid-cols-1 gap-3 md:grid-cols-3">
              <div className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] p-3.5">
                <div className="font-mono text-[11px] font-semibold text-[#334155]">
                  STEP 1 · TX 1 (CAS LOCK)
                </div>
                <p className="mt-1 text-xs font-semibold text-[#0f172a]">
                  OPEN &rarr; EOD_RUNNING
                </p>
                <p className="mt-0.5 text-[11px] text-[#334155]">
                  Atomically locks domain command dispatch across the tenant.
                </p>
              </div>

              <div className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] p-3.5">
                <div className="font-mono text-[11px] font-semibold text-[#334155]">
                  STEP 2 · NON-NESTED HOOKS
                </div>
                <p className="mt-1 text-xs font-semibold text-[#0f172a]">
                  {state.registeredCobHooksCount} Registered EOD Hook(s)
                </p>
                <p className="mt-0.5 text-[11px] text-[#334155]">
                  Executes bounded per-contract accruals &amp; delinquency hooks
                  outside Tx 1.
                </p>
              </div>

              <div className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] p-3.5">
                <div className="font-mono text-[11px] font-semibold text-[#334155]">
                  STEP 3 · TX 2 (ADVANCE + AUDIT)
                </div>
                <p className="mt-1 text-xs font-semibold text-[#0f172a]">
                  EOD_RUNNING &rarr; OPEN (+1 Day)
                </p>
                <p className="mt-0.5 text-[11px] text-[#334155]">
                  Advances businessDate, updates cobDate, increments dateEpoch,
                  and appends SHA-256 audit link.
                </p>
              </div>
            </div>

            {lastCobRun && (
              <div className="mt-4 rounded-md border border-[#0f4c3a]/25 bg-[#e6f0ec] p-3.5 font-mono text-xs text-[#0f4c3a]">
                <div className="font-semibold">
                  Last Run: {lastCobRun.commandId}
                </div>
                <div className="mt-1 text-[11px] mizan-tabular">
                  {lastCobRun.previousBusinessDate} &rarr;{" "}
                  {lastCobRun.newBusinessDate} (COB {lastCobRun.newCobDate} ·
                  Epoch Day {lastCobRun.newDateEpoch}) ·{" "}
                  {lastCobRun.hookResults.length} hook(s) executed.
                </div>
              </div>
            )}
          </div>
        </section>
      )}

      {/* ================================================================= */}
      {/* TAB 5: 50-KEY MAKER-CHECKER POLICY MATRIX                         */}
      {/* ================================================================= */}
      {activeTab === "POLICIES" && (
        <section
          role="tabpanel"
          aria-label="Maker-Checker Policy Matrix"
          className="space-y-4"
        >
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div className="flex flex-wrap items-center gap-2">
              <select
                aria-label="Filter by domain"
                value={policyDomainFilter}
                onChange={(e) => setPolicyDomainFilter(e.target.value)}
                className="h-8 rounded-md border border-[#ced4da] bg-white px-2.5 text-xs text-[#0f172a]"
              >
                <option value="ALL">All Domains (50)</option>
                {policyDomains.map((d) => (
                  <option key={d} value={d}>
                    {d}
                  </option>
                ))}
              </select>
              <span className="text-xs text-[#5b646c]">
                Showing {filteredPolicies.length} of 50 command policies
              </span>
            </div>

            {state.persistedPolicyCount < 50 && (
              <button
                type="button"
                onClick={handleSeedPolicies}
                disabled={isPending}
                className="inline-flex items-center gap-1.5 rounded-md border border-[#ced4da] bg-white px-3.5 py-2 text-xs font-semibold text-[#0f4c3a] hover:bg-[#e6f0ec] disabled:opacity-50"
              >
                <Database className="h-3.5 w-3.5" aria-hidden="true" />
                Seed 50-Key Policy Matrix ({state.persistedPolicyCount}/50)
              </button>
            )}
          </div>

          <div className="overflow-x-auto rounded-lg border border-[#dee2e6] bg-white">
            <table className="w-full border-collapse text-left text-xs">
              <thead className="sticky top-0 z-10 bg-[#f8f9fa]">
                <tr className="h-[40px] border-b border-[#dee2e6] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <th className="px-3.5">Command Key</th>
                  <th className="px-3">Domain</th>
                  <th className="px-3">Execution Mode</th>
                  <th className="px-3">Policy Mode</th>
                  <th className="px-3 text-right">Threshold</th>
                  <th className="px-3 text-right">Edit</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#dee2e6]">
                {filteredPolicies.map((p) => {
                  const isEditing = editingPolicyKey === p.commandKey;
                  return (
                    <tr
                      key={p.commandKey}
                      className="h-[40px] hover:bg-[#f1f5f9]"
                    >
                      <td className="px-3.5 font-mono font-semibold text-[#0f172a]">
                        {p.commandKey}
                      </td>
                      <td className="px-3 text-[#334155]">{p.domain}</td>
                      <td className="px-3 font-mono text-[11px] text-[#334155]">
                        {p.executionMode}
                      </td>
                      <td className="px-3">
                        {isEditing ? (
                          <select
                            aria-label={`Policy mode for ${p.commandKey}`}
                            value={editPolicyMode}
                            onChange={(e) =>
                              setEditPolicyMode(
                                e.target
                                  .value as MakerCheckerConfigDto["policyMode"]
                              )
                            }
                            className="h-7 rounded border border-[#ced4da] bg-white px-1.5 font-mono text-[11px]"
                          >
                            <option value="DISABLED">DISABLED</option>
                            <option value="ALWAYS_REQUIRED">
                              ALWAYS_REQUIRED
                            </option>
                            <option value="THRESHOLD_GATED">
                              THRESHOLD_GATED
                            </option>
                          </select>
                        ) : (
                          <StatusBadge
                            status={
                              p.policyMode === "ALWAYS_REQUIRED"
                                ? "PENDING_APPROVAL"
                                : p.policyMode === "THRESHOLD_GATED"
                                  ? "ACTIVE"
                                  : "CLOSED"
                            }
                            label={p.policyMode}
                          />
                        )}
                      </td>
                      <td className="px-3 text-right font-mono mizan-tabular whitespace-nowrap">
                        {isEditing ? (
                          <input
                            aria-label={`Threshold for ${p.commandKey}`}
                            type="text"
                            inputMode="decimal"
                            disabled={editPolicyMode !== "THRESHOLD_GATED"}
                            value={
                              editPolicyMode === "THRESHOLD_GATED"
                                ? editThresholdDecimal
                                : "0.00"
                            }
                            onChange={(e) =>
                              setEditThresholdDecimal(e.target.value)
                            }
                            className="h-7 w-24 rounded border border-[#ced4da] bg-white px-2 text-right font-mono text-[11px] disabled:bg-[#f1f5f9]"
                          />
                        ) : p.policyMode === "THRESHOLD_GATED" ? (
                          <span className="inline-flex items-center justify-end gap-1.5">
                            <span>
                              {formatMinor(
                                BigInt(p.thresholdMinor),
                                p.thresholdAsset
                              )}
                            </span>
                            <AssetUnitBadge assetCode={p.thresholdAsset} />
                          </span>
                        ) : (
                          "—"
                        )}
                      </td>
                      <td className="px-3 text-right">
                        {isEditing ? (
                          <div className="inline-flex items-center gap-1.5">
                            <button
                              type="button"
                              onClick={() => handleSavePolicy(p)}
                              disabled={isPending}
                              className="rounded bg-[#0f4c3a] px-2 py-1 text-[11px] font-semibold text-white hover:bg-[#0a3629]"
                            >
                              Stage
                            </button>
                            <button
                              type="button"
                              onClick={() => setEditingPolicyKey(null)}
                              className="rounded border border-[#dee2e6] bg-white px-2 py-1 text-[11px] text-[#334155]"
                            >
                              Cancel
                            </button>
                          </div>
                        ) : (
                          <button
                            type="button"
                            onClick={() => startEditPolicy(p)}
                            disabled={
                              p.executionMode === "MULTI_TX_ORCHESTRATOR"
                            }
                            aria-label={`Configure ${p.commandKey}`}
                            className="inline-flex h-7 w-7 items-center justify-center rounded text-[#334155] hover:bg-[#e7ebed] hover:text-[#0f172a] disabled:opacity-30"
                          >
                            <Sliders
                              className="h-3.5 w-3.5"
                              aria-hidden="true"
                            />
                          </button>
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>
      )}
      </div>
    </div>
  );
}
