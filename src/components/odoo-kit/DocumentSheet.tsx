"use client";

import type { ReactNode } from "react";

export interface DocumentSheetTab {
  readonly id: string;
  readonly label: string;
  readonly count?: number;
  readonly content: ReactNode;
}

export interface DocumentSheetProps {
  header?: ReactNode;
  metadata?: readonly { readonly label: string; readonly value: ReactNode }[];
  tabs?: readonly DocumentSheetTab[];
  activeTabId?: string;
  onTabChange?: (tabId: string) => void;
  children?: ReactNode;
  rail?: ReactNode;
  className?: string;
}

/**
 * Responsive Archetype 2C 2-pane Odoo 19 form sheet:
 * - Left ~63% #ffffff 24px-padded 8px-radius sheet (border-[#dee2e6])
 *   with header, optional 2-column metadata grid, and 39px notebook tabs.
 * - Right ~37% rail slot (typically ForensicAuditRail).
 */
export function DocumentSheet({
  header,
  metadata,
  tabs,
  activeTabId,
  onTabChange,
  children,
  rail,
  className = "",
}: DocumentSheetProps) {
  const currentTab =
    tabs && tabs.length > 0
      ? tabs.find((t) => t.id === activeTabId) ?? tabs[0]
      : undefined;

  return (
    <div
      className={`grid grid-cols-1 gap-4 p-4 lg:grid-cols-[minmax(0,63%)_minmax(0,37%)] ${className}`}
    >
      {/* Left 63% Form Sheet */}
      <section className="o_form_sheet min-w-0 space-y-5">
        {header && (
          <div className="border-b border-[#dee2e6] pb-4">{header}</div>
        )}

        {metadata && metadata.length > 0 && (
          <dl className="grid grid-cols-1 gap-x-8 gap-y-2.5 sm:grid-cols-2 text-xs">
            {metadata.map((item, idx) => (
              <div
                key={`${item.label}-${idx}`}
                className="flex items-baseline justify-between gap-3 border-b border-[#f1f5f9] pb-1.5"
              >
                <dt className="shrink-0 font-semibold text-[#334155]">
                  {item.label}
                </dt>
                <dd className="min-w-0 truncate text-right font-mono text-[#0f172a] mizan-tabular">
                  {item.value}
                </dd>
              </div>
            ))}
          </dl>
        )}

        {tabs && tabs.length > 0 && (
          <div>
            <div
              role="tablist"
              className="flex h-[39px] items-end gap-1 overflow-x-auto border-b border-[#dee2e6]"
            >
              {tabs.map((tab) => {
                const active = currentTab?.id === tab.id;
                return (
                  <button
                    key={tab.id}
                    type="button"
                    role="tab"
                    aria-selected={active}
                    onClick={() => onTabChange?.(tab.id)}
                    className={`inline-flex h-[38px] shrink-0 items-center gap-1.5 border-b-2 px-3 text-xs font-semibold transition-colors whitespace-nowrap ${
                      active
                        ? "border-[#0f4c3a] text-[#0f4c3a]"
                        : "border-transparent text-[#64748b] hover:border-[#ced4da] hover:text-[#0f172a]"
                    }`}
                  >
                    <span>{tab.label}</span>
                    {tab.count !== undefined && (
                      <span
                        className={`rounded-full px-1.5 py-0.5 font-mono text-[10px] mizan-tabular ${
                          active
                            ? "bg-[#e6f0ec] text-[#0f4c3a]"
                            : "bg-[#e7ebed] text-[#334155]"
                        }`}
                      >
                        {tab.count}
                      </span>
                    )}
                  </button>
                );
              })}
            </div>
            <div role="tabpanel" className="pt-4">
              {currentTab?.content}
            </div>
          </div>
        )}

        {children}
      </section>

      {/* Right 37% Forensic Rail Slot */}
      {rail ? <aside className="min-w-0">{rail}</aside> : null}
    </div>
  );
}
