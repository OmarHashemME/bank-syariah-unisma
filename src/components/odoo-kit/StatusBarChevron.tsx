"use client";

import type { ReactNode } from "react";
import type { StatusStage } from "./types";

export interface StatusBarChevronProps {
  actions?: ReactNode;
  stages: readonly StatusStage[];
  className?: string;
}

/**
 * Sticky 41px Odoo 19 workflow status bar with left action buttons slot
 * and right 27px clip-path chevron stages.
 */
export function StatusBarChevron({
  actions,
  stages,
  className = "",
}: StatusBarChevronProps) {
  return (
    <div
      className={`sticky top-[107px] z-10 flex min-h-[41px] flex-wrap items-center justify-between gap-2 border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-1.5 ${className}`}
    >
      <div className="flex flex-wrap items-center gap-2">{actions}</div>

      <ol
        aria-label="Workflow status stages"
        className="flex flex-wrap items-center gap-0.5"
      >
        {stages.map((stage) => {
          let stageClasses = "bg-[#e7ebed] text-[#334155]";
          if (stage.state === "active") {
            stageClasses = "bg-[#0f4c3a] text-white";
          } else if (stage.state === "completed") {
            stageClasses = "bg-[#e6f0ec] text-[#0f4c3a]";
          } else if (stage.state === "danger") {
            stageClasses = "bg-[rgba(239,68,68,0.15)] text-[#d23f3a]";
          }

          return (
            <li
              key={stage.id}
              aria-current={stage.state === "active" ? "step" : undefined}
              className={`odoo-chevron ${stageClasses}`}
            >
              {stage.label}
            </li>
          );
        })}
      </ol>
    </div>
  );
}
