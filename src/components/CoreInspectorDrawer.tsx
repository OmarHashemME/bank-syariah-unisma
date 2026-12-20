"use client";

import { useRef, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import {
  AlertTriangle,
  CheckCircle2,
  Database,
  RefreshCw,
  RotateCcw,
  ShieldCheck,
  X,
} from "lucide-react";
import type { CoreInspectorSnapshotDto } from "@/lib/registry/app-registry";

export type FirebaseHealthState =
  | { readonly status: "loading" }
  | {
      readonly status: "ok";
      readonly projectId: string;
      readonly databaseId: string;
      readonly credentialSource: string;
      readonly configSource: string;
      readonly latencyMs: number;
      readonly firestoreReachable: true;
    }
  | {
      readonly status: "error";
      readonly errorCode: string;
      readonly message: string;
      readonly remediation: string;
    };

interface CoreInspectorDrawerProps {
  open: boolean;
  onClose: () => void;
  snapshot: CoreInspectorSnapshotDto;
  health: FirebaseHealthState;
  onRefreshProbe: () => Promise<void>;
  onRefreshSnapshot: () => Promise<void>;
  onRotateEpoch: () => Promise<{ ok: boolean; message: string }>;
  isBusy: boolean;
}

export function CoreInspectorDrawer({
  open,
  onClose,
  snapshot,
  health,
  onRefreshProbe,
  onRefreshSnapshot,
  onRotateEpoch,
  isBusy,
}: CoreInspectorDrawerProps) {
  const [confirmRotate, setConfirmRotate] = useState(false);
  const [isRotating, setIsRotating] = useState(false);
  const rotatingRef = useRef(false);
  const [rotationFeedback, setRotationFeedback] = useState<{
    ok: boolean;
    message: string;
  } | null>(null);

  const handleConfirmRotate = async () => {
    if (rotatingRef.current) return;
    rotatingRef.current = true;
    setIsRotating(true);
    setRotationFeedback(null);
    try {
      const result = await onRotateEpoch();
      setRotationFeedback(result);
      if (result.ok) {
        setConfirmRotate(false);
      }
    } catch (err: unknown) {
      setRotationFeedback({
        ok: false,
        message:
          err instanceof Error
            ? `Network/server error during rotation: ${err.message}`
            : "Network/server error during rotation — refresh before retrying.",
      });
    } finally {
      rotatingRef.current = false;
      setIsRotating(false);
    }
  };

  return (
    <AnimatePresence>
      {open && (
        <>
          <motion.div
            key="inspector-backdrop"
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.16 }}
            onClick={onClose}
            className="fixed inset-0 z-40 bg-[#0b192c]/35 backdrop-blur-[1px]"
            aria-hidden="true"
          />

          <motion.aside
            key="inspector-panel"
            role="dialog"
            aria-modal="true"
            aria-label="Financial Core Inspector"
            initial={{ x: "100%", opacity: 0.95 }}
            animate={{ x: 0, opacity: 1 }}
            exit={{ x: "100%", opacity: 0.95 }}
            transition={{ duration: 0.18, ease: [0.16, 1, 0.3, 1] }}
            className="fixed inset-y-0 right-0 z-50 flex w-full max-w-md flex-col border-l border-[#dee2e6] bg-white text-[#0f172a] shadow-xl"
          >
            <div className="flex items-center justify-between border-b border-[#dee2e6] bg-[#f8f9fa] px-5 py-3.5">
              <div>
                <h2 className="font-display text-sm font-bold tracking-tight text-[#0f172a]">
                  Financial Core Inspector
                </h2>
                <p className="text-[11px] text-[#334155]">
                  Live execution context, epoch state, and Firestore probe
                </p>
              </div>
              <button
                type="button"
                onClick={onClose}
                aria-label="Close Financial Core Inspector"
                className="flex h-8 w-8 items-center justify-center rounded-md text-[#334155] transition-colors hover:bg-[#e7ebed] hover:text-[#0f172a] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0f4c3a]"
              >
                <X className="h-4 w-4" aria-hidden="true" />
              </button>
            </div>

            <div className="flex-1 space-y-5 overflow-y-auto px-5 py-5">
              {/* Execution Context & Epoch */}
              <section aria-labelledby="inspector-context-heading">
                <div className="mb-2.5 flex items-center justify-between">
                  <h3
                    id="inspector-context-heading"
                    className="text-[11px] font-semibold uppercase tracking-wider text-[#334155]"
                  >
                    Execution Context
                  </h3>
                  <button
                    type="button"
                    onClick={() => void onRefreshSnapshot()}
                    disabled={isBusy}
                    className="inline-flex items-center gap-1 rounded px-2 py-1 text-xs font-medium text-[#0a5c56] transition-colors hover:bg-[#e6f0ec] disabled:opacity-50"
                  >
                    <RefreshCw
                      className={`h-3 w-3 ${isBusy ? "animate-spin" : ""}`}
                      aria-hidden="true"
                    />
                    Refresh
                  </button>
                </div>

                <dl className="divide-y divide-[#dee2e6] rounded-lg border border-[#dee2e6] bg-[#f8f9fa] text-xs">
                  <div className="flex items-center justify-between px-3.5 py-2">
                    <dt className="text-[#334155]">Tenant / Active Epoch</dt>
                    <dd className="font-mono font-semibold text-[#0f172a] mizan-tabular">
                      {snapshot.tenantId} / {snapshot.epochId}
                    </dd>
                  </div>
                  <div className="flex items-center justify-between px-3.5 py-2">
                    <dt className="text-[#334155]">Business Date</dt>
                    <dd className="font-mono font-semibold text-[#0f172a] mizan-tabular">
                      {snapshot.businessDate}
                    </dd>
                  </div>
                  <div className="flex items-center justify-between px-3.5 py-2">
                    <dt className="text-[#334155]">Prior COB Date</dt>
                    <dd className="font-mono text-[#334155] mizan-tabular">
                      {snapshot.cobDate}
                    </dd>
                  </div>
                  <div className="flex items-center justify-between px-3.5 py-2">
                    <dt className="text-[#334155]">Date Epoch / Status</dt>
                    <dd className="font-mono font-semibold text-[#0f172a] mizan-tabular">
                      Day {snapshot.dateEpoch} · {snapshot.dayStatus}
                    </dd>
                  </div>
                  <div className="flex items-center justify-between px-3.5 py-2">
                    <dt className="text-[#334155]">Signed Actor / Role</dt>
                    <dd className="font-mono font-semibold text-[#0f172a]">
                      {snapshot.actorId} · {snapshot.role}
                    </dd>
                  </div>
                  <div className="flex items-center justify-between px-3.5 py-2">
                    <dt className="text-[#334155]">Active Office</dt>
                    <dd className="font-mono font-semibold text-[#0f172a]">
                      {snapshot.officeId}
                    </dd>
                  </div>
                </dl>
              </section>

              {/* Epoch Ledger Counters */}
              <section aria-labelledby="inspector-counters-heading">
                <h3
                  id="inspector-counters-heading"
                  className="mb-2.5 text-[11px] font-semibold uppercase tracking-wider text-[#334155]"
                >
                  Epoch Ledger Telemetry
                </h3>
                <div className="grid grid-cols-3 divide-x divide-[#dee2e6] rounded-lg border border-[#dee2e6] bg-white">
                  <div className="px-3 py-2.5">
                    <div className="text-[11px] text-[#334155]">Journals</div>
                    <div className="mt-1 font-mono text-lg font-semibold text-[#0f172a] mizan-tabular">
                      {snapshot.recentJournalCount}
                    </div>
                  </div>
                  <div className="px-3 py-2.5">
                    <div className="text-[11px] text-[#334155]">Approvals</div>
                    <div className="mt-1 font-mono text-lg font-semibold text-[#0f172a] mizan-tabular">
                      {snapshot.pendingApprovalCount}
                    </div>
                  </div>
                  <div className="px-3 py-2.5">
                    <div className="text-[11px] text-[#334155]">Audit Seq</div>
                    <div className="mt-1 font-mono text-lg font-semibold text-[#0f172a] mizan-tabular">
                      {snapshot.lastAuditSeq}
                    </div>
                  </div>
                </div>
                <div className="mt-2 flex items-center justify-between rounded-md border border-[#dee2e6] bg-[#e7ebed] px-3 py-1.5 font-mono text-[11px] text-[#334155]">
                  <span>SHA-256 Head</span>
                  <span className="font-semibold text-[#0f172a] mizan-tabular">
                    {snapshot.lastAuditHashPrefix}
                  </span>
                </div>
              </section>

              {/* Firebase Admin Health */}
              <section aria-labelledby="inspector-firebase-heading">
                <div className="mb-2.5 flex items-center justify-between">
                  <h3
                    id="inspector-firebase-heading"
                    className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-[#334155]"
                  >
                    <Database className="h-3.5 w-3.5" aria-hidden="true" />
                    Firebase Admin Connection
                  </h3>
                  <button
                    type="button"
                    onClick={() => void onRefreshProbe()}
                    disabled={health.status === "loading"}
                    className="inline-flex items-center gap-1 rounded px-2 py-1 text-xs font-medium text-[#0f4c3a] transition-colors hover:bg-[#e6f0ec] disabled:opacity-50"
                  >
                    <RefreshCw
                      className={`h-3 w-3 ${
                        health.status === "loading" ? "animate-spin" : ""
                      }`}
                      aria-hidden="true"
                    />
                    Re-probe
                  </button>
                </div>

                {health.status === "loading" && (
                  <div className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] px-4 py-3 text-xs text-[#334155]">
                    Running live Firestore read/write bootstrap probe...
                  </div>
                )}

                {health.status === "ok" && (
                  <div className="rounded-lg border border-[rgba(0,169,69,0.3)] bg-[rgba(0,169,69,0.08)] p-4">
                    <div className="flex items-center gap-2 text-xs font-semibold text-[#008818]">
                      <CheckCircle2 className="h-4 w-4 shrink-0" aria-hidden="true" />
                      <span>Firestore Reachable</span>
                      <span className="ml-auto font-mono mizan-tabular">
                        {health.latencyMs}ms
                      </span>
                    </div>
                    <dl className="mt-3 space-y-1.5 text-xs">
                      <div className="flex justify-between gap-2">
                        <dt className="text-[#334155]">Project ID</dt>
                        <dd className="truncate font-mono text-[#0f172a]">
                          {health.projectId}
                        </dd>
                      </div>
                      <div className="flex justify-between gap-2">
                        <dt className="text-[#334155]">Database ID</dt>
                        <dd className="truncate font-mono text-[#0f172a]">
                          {health.databaseId}
                        </dd>
                      </div>
                      <div className="flex justify-between gap-2">
                        <dt className="text-[#334155]">Credential</dt>
                        <dd className="truncate font-mono text-[#334155]">
                          {health.credentialSource}
                        </dd>
                      </div>
                      <div className="flex justify-between gap-2">
                        <dt className="text-[#334155]">Config Source</dt>
                        <dd className="truncate font-mono text-[#334155]">
                          {health.configSource}
                        </dd>
                      </div>
                    </dl>
                  </div>
                )}

                {health.status === "error" && (
                  <div className="rounded-lg border border-[rgba(239,68,68,0.3)] bg-[rgba(239,68,68,0.08)] p-4 text-xs">
                    <div className="flex items-center gap-2 font-semibold text-[#d23f3a]">
                      <AlertTriangle className="h-4 w-4 shrink-0" aria-hidden="true" />
                      <span>{health.errorCode}</span>
                    </div>
                    <p className="mt-2 leading-relaxed text-[#0f172a]">
                      {health.message}
                    </p>
                    <p className="mt-2 border-t border-[rgba(239,68,68,0.2)] pt-2 leading-relaxed text-[#334155]">
                      {health.remediation}
                    </p>
                  </div>
                )}
              </section>

              {/* Non-Destructive Epoch Rotation */}
              <section
                aria-labelledby="inspector-rotation-heading"
                className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] p-4"
              >
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <h3
                      id="inspector-rotation-heading"
                      className="text-xs font-semibold text-[#0f172a]"
                    >
                      Non-Destructive Demo Epoch Reset
                    </h3>
                    <p className="mt-1 text-[11px] leading-relaxed text-[#334155]">
                      Archives <span className="font-mono">{snapshot.epochId}</span>{" "}
                      with full audit history intact and activates the next clean
                      epoch at business date 2026-01-15.
                    </p>
                  </div>
                  <ShieldCheck
                    className="h-4 w-4 shrink-0 text-[#0f4c3a]"
                    aria-hidden="true"
                  />
                </div>

                {!confirmRotate ? (
                  <button
                    type="button"
                    onClick={() => {
                      setRotationFeedback(null);
                      setConfirmRotate(true);
                    }}
                    disabled={isBusy || isRotating || health.status !== "ok"}
                    className="mt-3 inline-flex w-full items-center justify-center gap-2 rounded-md border border-[#ced4da] bg-white px-4 py-2 text-xs font-semibold text-[#0f172a] transition-colors hover:bg-[#e7ebed] disabled:cursor-not-allowed disabled:opacity-50"
                  >
                    <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" />
                    Reset Demo Epoch
                  </button>
                ) : (
                  <div className="mt-3 space-y-2 rounded-md border border-[rgba(245,158,11,0.35)] bg-[rgba(245,158,11,0.12)] p-3">
                    <p className="text-xs font-medium text-[#9a6b01]">
                      Archive {snapshot.epochId} and rotate to the next epoch?
                    </p>
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => void handleConfirmRotate()}
                        disabled={isBusy || isRotating}
                        className="rounded-md bg-[#0f4c3a] px-3 py-1.5 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:cursor-not-allowed disabled:opacity-50"
                      >
                        {isBusy || isRotating ? "Rotating..." : "Confirm Rotation"}
                      </button>
                      <button
                        type="button"
                        onClick={() => setConfirmRotate(false)}
                        disabled={isBusy || isRotating}
                        className="rounded-md border border-[#ced4da] bg-white px-3 py-1.5 text-xs font-medium text-[#334155] transition-colors hover:bg-[#e7ebed] disabled:opacity-50"
                      >
                        Cancel
                      </button>
                    </div>
                  </div>
                )}

                {rotationFeedback && (
                  <p
                    role="status"
                    className={`mt-2.5 text-xs font-medium ${
                      rotationFeedback.ok ? "text-[#008818]" : "text-[#d23f3a]"
                    }`}
                  >
                    {rotationFeedback.message}
                  </p>
                )}
              </section>
            </div>
          </motion.aside>
        </>
      )}
    </AnimatePresence>
  );
}
