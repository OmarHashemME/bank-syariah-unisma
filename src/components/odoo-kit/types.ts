import type { ReactNode } from "react";

export type BadgeTone =
  | "info"
  | "warning"
  | "success"
  | "neutral"
  | "danger"
  | "muted_reversal";

const TONE_MAP: Readonly<Record<string, BadgeTone>> = {
  // Info
  DRAFT: "info",
  STAGED: "info",
  STAGED_FOR_APPROVAL: "info",
  OPEN: "info",
  PENDING: "info",
  QUEUED: "info",
  SCHEDULED: "info",
  NEW: "info",
  DECLARED: "info",
  INITIATED: "info",
  EXECUTING: "info",
  SETTLING: "info",
  NEUTRAL: "info",
  // Warning
  PENDING_APPROVAL: "warning",
  AWAITING_APPROVAL: "warning",
  PARTIALLY_DELIVERED: "warning",
  EXTENDED: "warning",
  IN_REVIEW: "warning",
  PARTIAL: "warning",
  EARMARKED: "warning",
  EOD_RUNNING: "warning",
  // Success
  ACTIVE: "success",
  SETTLED: "success",
  VERIFIED: "success",
  APPROVED: "success",
  APPROVED_AND_EXECUTED: "success",
  DIRECT_EXECUTED: "success",
  ORCHESTRATOR_COMPLETED: "success",
  PROCESSED: "success",
  PAID: "success",
  PASS: "success",
  "ZERO VARIANCE": "success",
  ZERO_VARIANCE: "success",
  COMPLETED: "success",
  MATCHED: "success",
  BALANCED: "success",
  RECEIVED: "success",
  ENFORCED: "success",
  // Neutral
  POSTED: "neutral",
  CLOSED: "neutral",
  ARCHIVED: "neutral",
  DEPRECATED: "neutral",
  LOCKED: "neutral",
  READ_ONLY: "neutral",
  // Danger
  OVERDUE: "danger",
  REJECTED: "danger",
  FAILED: "danger",
  FAIL: "danger",
  BREACH: "danger",
  DEFAULTED: "danger",
  VARIANCE: "danger",
  BROKEN: "danger",
  WRITTEN_OFF: "danger",
  OFFLINE: "danger",
  ERROR: "danger",
  // Muted Reversal
  REVERSED: "muted_reversal",
  CANCELLED: "muted_reversal",
  VOIDED: "muted_reversal",
  REDEEMED: "muted_reversal",
};

/**
 * Resolves any V3.1 domain status string into an Odoo 19 + BSS semantic badge tone.
 * Never truncates unknown statuses — falls back gracefully to `warning`.
 */
export function resolveStatusTone(status: string): BadgeTone {
  const normalized = status.trim().toUpperCase().replace(/\s+/g, "_");
  if (TONE_MAP[normalized]) {
    return TONE_MAP[normalized];
  }
  const upper = status.trim().toUpperCase();
  if (TONE_MAP[upper]) {
    return TONE_MAP[upper];
  }
  if (upper.includes("ZERO VARIANCE")) {
    return "success";
  }
  if (upper.includes("VARIANCE") || upper.includes("BREACH") || upper.includes("FAIL")) {
    return "danger";
  }
  if (upper.includes("PENDING") || upper.includes("AWAITING") || upper.includes("PARTIAL")) {
    return "warning";
  }
  if (upper.includes("REVERS") || upper.includes("CANCEL") || upper.includes("VOID")) {
    return "muted_reversal";
  }
  if (typeof console !== "undefined" && typeof console.warn === "function") {
    console.warn(`[odoo-kit] Unmapped V3.1 domain status tone: "${status}"`);
  }
  return "warning";
}

const BADGE_TONE_CLASSES: Readonly<Record<BadgeTone, string>> = {
  info: "text-[#0A5C56] bg-[#E6F4F1] border-[#B2DFDB]",
  warning: "text-[#8A5A00] bg-[#FAF4E6] border-[rgba(138,90,0,0.3)]",
  success: "text-[#008818] bg-[rgba(0,169,69,0.14)] border-[rgba(0,169,69,0.3)]",
  neutral: "text-[#212529] bg-[#E9ECEF] border-[#CED4DA]",
  danger: "text-[#CB2F2F] bg-[rgba(203,47,47,0.12)] border-[rgba(203,47,47,0.3)]",
  muted_reversal: "text-[#5B646C] bg-[#E9ECEF] border-[#CED4DA]",
};

export function getBadgeToneClasses(tone: BadgeTone): string {
  return BADGE_TONE_CLASSES[tone];
}

export interface StatusStage {
  readonly id: string;
  readonly label: string;
  readonly state: "completed" | "active" | "upcoming" | "danger";
}

export interface BreadcrumbItem {
  readonly label: string;
  readonly href?: string;
}

export interface ControlPanelFacet {
  readonly id: string;
  readonly label: string;
  readonly value?: string;
  readonly onRemove?: () => void;
}

export interface DataTableColumn<T> {
  readonly key: string;
  readonly header: string;
  readonly align?: "left" | "right" | "center";
  readonly width?: string;
  readonly numeric?: boolean;
  readonly isGoldCustody?: boolean;
  readonly className?: string;
  readonly headerClassName?: string;
  readonly render: (row: T, index: number) => ReactNode;
}

export interface AssetTotalSummary {
  readonly assetCode: "USD" | "GOLD_G" | "SPEC_UNIT" | string;
  readonly label?: string;
  readonly formattedValue: string;
  readonly count?: number;
}

export interface AuditRailEntry {
  readonly id: string;
  readonly auditSeq: number;
  readonly commandKey: string;
  readonly actorId: string;
  readonly timestampIso: string;
  readonly hashPrefix: string;
  readonly summary?: string;
  readonly note?: string;
}
