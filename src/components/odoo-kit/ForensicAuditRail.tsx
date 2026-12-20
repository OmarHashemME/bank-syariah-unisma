"use client";

import { useState } from "react";
import { FileCheck2, MessageSquareText, Shield } from "lucide-react";
import type { AuditRailEntry } from "./types";

export interface ForensicAuditRailProps {
  entries: readonly AuditRailEntry[];
  notes?: readonly AuditRailEntry[];
  emptyAuditMessage?: string;
  emptyNotesMessage?: string;
  title?: string;
  className?: string;
}

/**
 * 37% Right Forensic Audit Rail:
 * - Tab 1: Immutable SHA-256 Audit Trail (auditSeq, commandKey, actorId, timestampIso, truncated hash)
 * - Tab 2: Append-Only Compliance Notes
 */
export function ForensicAuditRail({
  entries,
  notes,
  emptyAuditMessage = "No immutable audit entries recorded for this scope yet.",
  emptyNotesMessage = "No append-only compliance notes recorded.",
  title = "Forensic Audit Rail",
  className = "",
}: ForensicAuditRailProps) {
  const [activeTab, setActiveTab] = useState<"audit" | "notes">("audit");
  const complianceNotes =
    notes ?? entries.filter((entry) => Boolean(entry.note && entry.note.trim()));

  return (
    <div
      className={`overflow-hidden rounded-lg border border-[#dee2e6] bg-white ${className}`}
    >
      <div className="flex items-center justify-between border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
        <div className="flex items-center gap-2 text-xs font-semibold text-[#0f172a]">
          <Shield className="h-3.5 w-3.5 text-[#0f4c3a]" aria-hidden="true" />
          <span>{title}</span>
        </div>
        <span className="rounded bg-[#e7ebed] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#334155]">
          SHA-256
        </span>
      </div>

      {/* Tabs */}
      <div role="tablist" className="flex border-b border-[#dee2e6] bg-[#f8f9fa]">
        <button
          type="button"
          role="tab"
          aria-selected={activeTab === "audit"}
          onClick={() => setActiveTab("audit")}
          className={`flex flex-1 items-center justify-center gap-1.5 border-b-2 px-3 py-2 text-[11px] font-semibold transition-colors ${
            activeTab === "audit"
              ? "border-[#0f4c3a] bg-white text-[#0f4c3a]"
              : "border-transparent text-[#64748b] hover:text-[#0f172a]"
          }`}
        >
          <FileCheck2 className="h-3.5 w-3.5" aria-hidden="true" />
          <span>Audit Trail</span>
          <span className="rounded-full bg-[#e7ebed] px-1.5 font-mono text-[10px] text-[#334155] mizan-tabular">
            {entries.length}
          </span>
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={activeTab === "notes"}
          onClick={() => setActiveTab("notes")}
          className={`flex flex-1 items-center justify-center gap-1.5 border-b-2 px-3 py-2 text-[11px] font-semibold transition-colors ${
            activeTab === "notes"
              ? "border-[#0f4c3a] bg-white text-[#0f4c3a]"
              : "border-transparent text-[#64748b] hover:text-[#0f172a]"
          }`}
        >
          <MessageSquareText className="h-3.5 w-3.5" aria-hidden="true" />
          <span>Compliance Notes</span>
          <span className="rounded-full bg-[#e7ebed] px-1.5 font-mono text-[10px] text-[#334155] mizan-tabular">
            {complianceNotes.length}
          </span>
        </button>
      </div>

      {/* Tab Body */}
      <div className="max-h-[540px] overflow-y-auto p-3">
        {activeTab === "audit" ? (
          entries.length === 0 ? (
            <p className="px-2 py-6 text-center text-xs text-[#64748b]">
              {emptyAuditMessage}
            </p>
          ) : (
            <ol className="space-y-2">
              {entries.map((entry) => (
                <li
                  key={entry.id}
                  className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] p-2.5 text-xs"
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-mono text-[11px] font-semibold text-[#0f4c3a] mizan-tabular">
                      #{entry.auditSeq}
                    </span>
                    <span className="truncate font-mono text-[10px] text-[#64748b] mizan-tabular">
                      {entry.timestampIso}
                    </span>
                  </div>
                  <div className="mt-1 font-mono text-[11px] font-semibold text-[#0f172a] break-all">
                    {entry.commandKey}
                  </div>
                  {entry.summary && (
                    <p className="mt-1 text-[11px] leading-snug text-[#334155]">
                      {entry.summary}
                    </p>
                  )}
                  <div className="mt-1.5 flex items-center justify-between gap-2 border-t border-[#dee2e6] pt-1.5 font-mono text-[10px] text-[#64748b]">
                    <span className="truncate">actor: {entry.actorId}</span>
                    <span
                      title={entry.hashPrefix}
                      className="shrink-0 rounded bg-[#e7ebed] px-1.5 py-0.5 text-[#334155] mizan-tabular"
                    >
                      {entry.hashPrefix.length > 14
                        ? `${entry.hashPrefix.slice(0, 14)}…`
                        : entry.hashPrefix}
                    </span>
                  </div>
                </li>
              ))}
            </ol>
          )
        ) : complianceNotes.length === 0 ? (
          <p className="px-2 py-6 text-center text-xs text-[#64748b]">
            {emptyNotesMessage}
          </p>
        ) : (
          <ol className="space-y-2">
            {complianceNotes.map((entry) => (
              <li
                key={`note-${entry.id}`}
                className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] p-2.5 text-xs"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-semibold text-[#0f172a]">
                    {entry.actorId}
                  </span>
                  <span className="font-mono text-[10px] text-[#64748b] mizan-tabular">
                    {entry.timestampIso}
                  </span>
                </div>
                <p className="mt-1.5 text-[11px] leading-relaxed text-[#334155]">
                  {entry.note ?? entry.summary}
                </p>
                <div className="mt-1.5 font-mono text-[10px] text-[#64748b] mizan-tabular">
                  Seq #{entry.auditSeq} · {entry.commandKey}
                </div>
              </li>
            ))}
          </ol>
        )}
      </div>
    </div>
  );
}
