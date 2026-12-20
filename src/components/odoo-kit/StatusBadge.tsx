"use client";

import { getBadgeToneClasses, resolveStatusTone, type BadgeTone } from "./types";

interface StatusBadgeProps {
  status: string;
  tone?: BadgeTone;
  label?: string;
  className?: string;
}

/**
 * Odoo 19 + Mizan pill badge. Never truncates V3.1 domain statuses.
 */
export function StatusBadge({
  status,
  tone,
  label,
  className = "",
}: StatusBadgeProps) {
  const resolvedTone = tone ?? resolveStatusTone(status);
  const displayText = label ?? status.replace(/_/g, " ");

  return (
    <span
      className={`inline-flex items-center rounded-full border px-2 py-0.5 text-[11px] font-semibold leading-tight tracking-wide whitespace-nowrap ${getBadgeToneClasses(resolvedTone)} ${className}`}
    >
      {displayText}
    </span>
  );
}

interface AssetUnitBadgeProps {
  assetCode: string;
  label?: string;
  className?: string;
}

/**
 * Dedicated asset unit badge implementing the Gold Custody Guardrail:
 * - GOLD_G: Bullion Brass (#8a5a00 on rgba(180,130,44,0.14)) so operators
 *   never confuse scale-3 gold grams with scale-2 USD.
 * - USD: Neutral slate.
 * - SPEC_UNIT: Jade/teal.
 */
export function AssetUnitBadge({
  assetCode,
  label,
  className = "",
}: AssetUnitBadgeProps) {
  const normalized = assetCode.trim().toUpperCase();
  const display = label ?? normalized;

  let toneClasses =
    "text-[#334155] bg-[#e7ebed] border-[#ced4da]";
  if (normalized === "GOLD_G") {
    toneClasses =
      "text-[#8a5a00] bg-[rgba(180,130,44,0.14)] border-[rgba(180,130,44,0.35)]";
  } else if (normalized === "SPEC_UNIT") {
    toneClasses =
      "text-[#0a5c56] bg-[rgba(10,92,86,0.12)] border-[rgba(10,92,86,0.28)]";
  }

  return (
    <span
      className={`inline-flex items-center rounded border px-1.5 py-0.5 font-mono text-[10px] font-semibold tracking-wider whitespace-nowrap mizan-tabular ${toneClasses} ${className}`}
    >
      {display}
    </span>
  );
}
