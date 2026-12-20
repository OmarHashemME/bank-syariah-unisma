"use client";

import { useEffect } from "react";
import Link from "next/link";
import {
  Building2,
  Clock,
  ShieldCheck,
  UserCog,
  X,
} from "lucide-react";
import { BSS_APPS } from "./bss-directory";
import { useBssSession } from "./BssSessionContext";

interface BssProfileModalProps {
  open: boolean;
  onClose: () => void;
  onSwitchRole: () => void;
}

export function BssProfileModal({
  open,
  onClose,
  onSwitchRole,
}: BssProfileModalProps) {
  const { state, activeRole, activeOffice } = useBssSession();

  useEffect(() => {
    if (!open) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") onClose();
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [open, onClose]);

  if (!open) return null;

  const displayName = state.fullName || "UNISMA Student";
  const initials = displayName
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase() ?? "")
    .join("");

  const focusApps = BSS_APPS.filter((app) =>
    activeRole.focusAppIds.includes(app.id)
  );

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="My Profile & Authority"
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-xs"
      onClick={onClose}
    >
      <div
        className="w-full max-w-xl overflow-hidden rounded-2xl border border-[#DEE2E6] bg-white shadow-2xl"
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div className="flex items-start justify-between gap-4 border-b border-[#0A382A] bg-gradient-to-br from-[#082E23] via-[#0F4C3A] to-[#135C48] px-6 py-5 text-white">
          <div className="flex items-center gap-3.5 min-w-0">
            <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full border-2 border-[#C59B27] bg-white text-sm font-bold text-[#0F4C3A]">
              {initials || "BS"}
            </div>
            <div className="min-w-0">
              <h2 className="truncate font-display text-lg font-bold text-white">
                {displayName}
              </h2>
              <p className="truncate font-mono text-xs text-[#D1FAE5]">
                {state.email || "student@unisma.ac.id"}
              </p>
              <div className="mt-1.5 flex flex-wrap items-center gap-1.5">
                <span className="rounded-full border border-[#C59B27]/50 bg-[#C59B27]/20 px-2 py-0.5 text-[10.5px] font-semibold text-[#F4DDA0]">
                  {activeRole.name}
                </span>
                <span className="rounded-full border border-white/20 bg-white/10 px-2 py-0.5 font-mono text-[10.5px] text-white">
                  {activeRole.kernelRole}
                </span>
              </div>
            </div>
          </div>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close profile dialog"
            className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md text-white/80 transition-colors hover:bg-white/15 hover:text-white"
          >
            <X className="h-4 w-4" aria-hidden="true" />
          </button>
        </div>

        {/* Body */}
        <div className="max-h-[70vh] space-y-5 overflow-y-auto px-6 py-5 text-xs text-[#212529]">
          {/* Role & Authority */}
          <section className="rounded-xl border border-[#DEE2E6] bg-[#F8F9FA] p-4">
            <div className="flex items-center gap-2 font-semibold text-[#0F4C3A]">
              <ShieldCheck className="h-4 w-4" aria-hidden="true" />
              <span>Role &amp; Authority</span>
              <span className="ml-auto rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-2 py-0.5 text-[10px] font-semibold text-[#0A5C56]">
                {activeRole.lineOfDefense}
              </span>
            </div>
            <div className="mt-2 font-medium text-[#0F172A]">
              {activeRole.indonesianTitle}
            </div>
            <p className="mt-1 leading-relaxed text-[#495057]">
              {activeRole.description}
            </p>
          </section>

          {/* Assigned Branch */}
          <section className="rounded-xl border border-[#DEE2E6] bg-white p-4">
            <div className="flex items-center gap-2 font-semibold text-[#0F4C3A]">
              <Building2 className="h-4 w-4" aria-hidden="true" />
              <span>Assigned Branch</span>
              <span className="ml-auto font-mono text-[10.5px] font-semibold text-[#5B646C]">
                {activeOffice.code}
              </span>
            </div>
            <div className="mt-2 text-[13px] font-semibold text-[#0F172A]">
              {activeOffice.name}
            </div>
            <p className="mt-0.5 text-[#5B646C]">{activeOffice.addressAnchor}</p>
            <div className="mt-3 grid grid-cols-2 gap-2.5">
              <div className="rounded-lg border border-[#E5E7EB] bg-[#F8F9FA] px-3 py-2">
                <div className="text-[10.5px] text-[#5B646C]">Approval Limit (BWMP)</div>
                <div className="mt-0.5 font-mono text-xs font-bold text-[#0F4C3A]">
                  {activeOffice.bwmpTier} · {activeOffice.defaultBwmpLimit}
                </div>
              </div>
              <div className="rounded-lg border border-[#E5E7EB] bg-[#F8F9FA] px-3 py-2">
                <div className="flex items-center gap-1 text-[10.5px] text-[#5B646C]">
                  <Clock className="h-3 w-3" aria-hidden="true" />
                  <span>Service Hours</span>
                </div>
                <div className="mt-0.5 text-[11px] font-medium text-[#212529]">
                  Mon–Thu 08–16 · Fri 08–11:30 / 13–16
                </div>
              </div>
            </div>
          </section>

          {/* Authorized Focus Modules */}
          <section>
            <div className="mb-2 text-[11px] font-semibold uppercase tracking-wider text-[#5B646C]">
              Authorized Focus Modules ({focusApps.length})
            </div>
            <div className="flex flex-wrap gap-2">
              {focusApps.map((app) => (
                <Link
                  key={app.id}
                  href={app.href}
                  onClick={onClose}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-[#B2DFDB] bg-[#E6F4F1] px-3 py-1.5 text-[11.5px] font-semibold text-[#0F4C3A] transition-colors hover:bg-[#0F4C3A] hover:text-white"
                >
                  <span>{app.name}</span>
                </Link>
              ))}
            </div>
          </section>
        </div>

        {/* Footer */}
        <div className="flex items-center justify-between gap-2 border-t border-[#DEE2E6] bg-[#F8F9FA] px-6 py-3.5">
          <button
            type="button"
            onClick={() => {
              onClose();
              onSwitchRole();
            }}
            className="inline-flex h-9 items-center gap-1.5 rounded-lg bg-[#0F4C3A] px-4 text-xs font-semibold text-white transition-colors hover:bg-[#0A382A]"
          >
            <UserCog className="h-3.5 w-3.5" aria-hidden="true" />
            <span>Switch Role / Branch</span>
          </button>
          <button
            type="button"
            onClick={onClose}
            className="inline-flex h-9 items-center rounded-lg border border-[#CED4DA] bg-white px-4 text-xs font-medium text-[#212529] transition-colors hover:bg-[#F1F3F5]"
          >
            Close
          </button>
        </div>
      </div>
    </div>
  );
}
