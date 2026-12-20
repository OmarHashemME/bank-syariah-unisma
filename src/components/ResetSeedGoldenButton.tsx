"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { AlertCircle, CheckCircle2, RotateCcw, Sparkles } from "lucide-react";
import { resetAndSeedGoldenEpochAction } from "@/app/actions/session-actions";

interface ResetSeedGoldenButtonProps {
  currentEpochId: string;
  actorRole: string;
}

export function ResetSeedGoldenButton({
  currentEpochId,
  actorRole,
}: ResetSeedGoldenButtonProps) {
  const router = useRouter();
  const [isPending, startTransition] = useTransition();
  const [feedback, setFeedback] = useState<{
    ok: boolean;
    message: string;
  } | null>(null);

  const isReadOnly = actorRole === "AUDITOR" || actorRole === "TELLER";

  const handleResetAndSeed = () => {
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await resetAndSeedGoldenEpochAction(currentEpochId);
        if (res.ok) {
          setFeedback({
            ok: true,
            message: `Seeded ${res.data.epochId} · ${res.data.invariants.auditRowsPassed}/${res.data.invariants.totalAuditRows} zero variance · 1 pending approval (${res.data.pendingApprovalCommandId}).`,
          });
          router.refresh();
        } else {
          setFeedback({
            ok: false,
            message: `${res.code}: ${res.message}`,
          });
        }
      } catch (err: unknown) {
        setFeedback({
          ok: false,
          message:
            err instanceof Error
              ? `Seed failed: ${err.message}`
              : "Unexpected error while seeding golden epoch.",
        });
      }
    });
  };

  return (
    <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-slate-200 bg-white px-4 py-2.5">
      <div className="flex items-center gap-2 text-xs text-slate-600">
        <Sparkles className="h-3.5 w-3.5 text-emerald-700 shrink-0" aria-hidden="true" />
        <span className="font-medium text-slate-900">Demo Epoch Controls</span>
        <span aria-hidden="true" className="text-slate-300">·</span>
        <span className="font-mono text-slate-500 tabular-nums">
          Active {currentEpochId}
        </span>
        {feedback && (
          <span
            role="status"
            className={`inline-flex items-center gap-1 rounded-md px-2 py-0.5 text-xs font-medium ${
              feedback.ok
                ? "bg-emerald-50 text-emerald-800 border border-emerald-200"
                : "bg-rose-50 text-rose-800 border border-rose-200"
            }`}
          >
            {feedback.ok ? (
              <CheckCircle2 className="h-3 w-3 shrink-0" aria-hidden="true" />
            ) : (
              <AlertCircle className="h-3 w-3 shrink-0" aria-hidden="true" />
            )}
            <span>{feedback.message}</span>
          </span>
        )}
      </div>

      <button
        type="button"
        onClick={handleResetAndSeed}
        disabled={isPending || isReadOnly}
        title={
          isReadOnly
            ? `Role ${actorRole} cannot reset and seed demo epochs`
            : "Rotate to a fresh epoch and execute the deterministic zero-fake-ledger golden path"
        }
        className="inline-flex items-center gap-1.5 rounded-lg border border-emerald-700 bg-emerald-700 px-3 py-1.5 text-xs font-medium text-white transition-colors hover:bg-emerald-800 disabled:cursor-not-allowed disabled:border-slate-300 disabled:bg-slate-200 disabled:text-slate-500 whitespace-nowrap shrink-0"
      >
        <RotateCcw
          className={`h-3.5 w-3.5 ${isPending ? "animate-spin" : ""}`}
          aria-hidden="true"
        />
        {isPending ? "Seeding Golden Epoch..." : "Reset & Seed Golden Epoch"}
      </button>
    </div>
  );
}
