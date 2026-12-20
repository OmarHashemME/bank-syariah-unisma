"use client";

import type { ReactNode } from "react";
import Link from "next/link";
import {
  ArrowLeft,
  ChevronRight,
  FileText,
  LayoutGrid,
  List,
  Plus,
  Search,
  X,
} from "lucide-react";
import type { BreadcrumbItem, ControlPanelFacet } from "./types";

export type ControlPanelViewMode = "list" | "kanban" | "form";

export interface ControlPanelProps {
  breadcrumbs?: readonly BreadcrumbItem[];
  title?: string;
  primaryActionLabel?: string;
  onPrimaryAction?: () => void;
  primaryActionDisabled?: boolean;
  primaryActionSlot?: ReactNode;
  searchValue?: string;
  onSearchChange?: (value: string) => void;
  searchPlaceholder?: string;
  facets?: readonly ControlPanelFacet[];
  recordCountLabel?: string;
  limitWindowLabel?: string;
  activeView?: ControlPanelViewMode;
  availableViews?: readonly ControlPanelViewMode[];
  onViewChange?: (view: ControlPanelViewMode) => void;
  rightSlot?: ReactNode;
  className?: string;
}

export function ControlPanel({
  breadcrumbs,
  title,
  primaryActionLabel,
  onPrimaryAction,
  primaryActionDisabled = false,
  primaryActionSlot,
  searchValue,
  onSearchChange,
  searchPlaceholder = "Search records...",
  facets,
  recordCountLabel,
  limitWindowLabel,
  activeView,
  availableViews,
  onViewChange,
  rightSlot,
  className = "",
}: ControlPanelProps) {
  const showSearch = onSearchChange !== undefined || (facets && facets.length > 0);
  const showViews =
    availableViews && availableViews.length > 0 && onViewChange !== undefined;

  return (
    <div
      className={`o_control_panel sticky top-[46px] z-20 flex min-h-[56px] flex-wrap items-center justify-between gap-3 border-b border-[#DEE2E6] bg-white px-4 py-2 lg:flex-nowrap ${className}`}
    >
      {/* Left: Clean Breadcrumbs / Page Title (Odoo-inspired calm entry) */}
      <div className="flex min-w-0 items-center gap-3 shrink-0">
        <div className="min-w-0">
          {breadcrumbs && breadcrumbs.length > 0 ? (
            <nav aria-label="Breadcrumb" className="flex items-center gap-1.5 text-[13px]">
              {breadcrumbs.map((crumb, idx) => {
                const isLast = idx === breadcrumbs.length - 1;
                return (
                  <span key={`${crumb.label}-${idx}`} className="inline-flex items-center gap-1.5 min-w-0">
                    {idx > 0 && (
                      <ChevronRight
                        className="h-3.5 w-3.5 shrink-0 text-[#94A3B8]"
                        aria-hidden="true"
                      />
                    )}
                    {crumb.href && !isLast ? (
                      <Link
                        href={crumb.href}
                        className="truncate text-[#0A5C56] hover:underline font-medium"
                      >
                        {crumb.label}
                      </Link>
                    ) : (
                      <span
                        className={`truncate ${
                          isLast
                            ? "font-display text-[15px] font-bold tracking-tight text-[#0F172A]"
                            : "text-[#5B646C] font-medium"
                        }`}
                      >
                        {crumb.label}
                      </span>
                    )}
                  </span>
                );
              })}
            </nav>
          ) : title ? (
            <h1 className="truncate font-display text-[15px] font-bold tracking-tight text-[#0F172A]">
              {title}
            </h1>
          ) : null}
        </div>
      </div>

      {/* Center: 37px Pill Search Input with Removable Facets */}
      {showSearch && (
        <div className="flex min-w-0 flex-1 items-center justify-center px-1">
          <div className="flex min-h-[36px] w-full max-w-xl flex-wrap items-center gap-1.5 rounded-full border border-[#CED4DA] bg-white px-3 py-1 transition-colors focus-within:border-[#0F4C3A] focus-within:ring-1 focus-within:ring-[#0F4C3A]/25">
            <Search
              className="h-3.5 w-3.5 shrink-0 text-[#5B646C]"
              aria-hidden="true"
            />
            {facets?.map((facet) => (
              <span
                key={facet.id}
                className="inline-flex items-center gap-1 rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-2 py-0.5 text-[11px] font-medium text-[#0A5C56] whitespace-nowrap"
              >
                <span className="font-semibold">{facet.label}</span>
                {facet.value && (
                  <span className="opacity-90">: {facet.value}</span>
                )}
                {facet.onRemove && (
                  <button
                    type="button"
                    onClick={facet.onRemove}
                    aria-label={`Remove filter ${facet.label}`}
                    className="ml-0.5 rounded-full p-0.5 hover:bg-[#0A5C56]/15"
                  >
                    <X className="h-2.5 w-2.5" aria-hidden="true" />
                  </button>
                )}
              </span>
            ))}
            {onSearchChange && (
              <input
                type="search"
                value={searchValue ?? ""}
                onChange={(e) => onSearchChange(e.target.value)}
                placeholder={searchPlaceholder}
                aria-label={searchPlaceholder}
                className="min-w-[120px] flex-1 bg-transparent text-xs text-[#212529] placeholder:text-[#5B646C] outline-none"
              />
            )}
          </div>
        </div>
      )}

      {/* Right: Optional Secondary Controls + Pager + View Switcher + Primary Action (+ New) at FAR RIGHT */}
      <div className="flex shrink-0 items-center gap-2">
        {rightSlot}

        {recordCountLabel && (
          <span className="font-mono text-xs text-[#495057] mizan-tabular whitespace-nowrap">
            {recordCountLabel}
          </span>
        )}

        {limitWindowLabel && (
          <span className="inline-flex items-center rounded border border-[#CED4DA] bg-[#E9ECEF] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#495057] mizan-tabular whitespace-nowrap">
            {limitWindowLabel}
          </span>
        )}

        {showViews && (
          <div
            role="group"
            aria-label="Switch view mode"
            className="inline-flex items-center overflow-hidden rounded border border-[#CED4DA] bg-white"
          >
            {availableViews.map((view) => {
              const active = activeView === view;
              const Icon =
                view === "list"
                  ? List
                  : view === "kanban"
                    ? LayoutGrid
                    : FileText;
              const label =
                view === "list"
                  ? "List view"
                  : view === "kanban"
                    ? "Kanban view"
                    : "Form view";
              return (
                <button
                  key={view}
                  type="button"
                  onClick={() => onViewChange(view)}
                  aria-label={label}
                  aria-pressed={active}
                  title={label}
                  className={`inline-flex h-[27px] w-[32px] items-center justify-center border-r border-[#DEE2E6] last:border-r-0 transition-colors ${
                    active
                      ? "bg-[#E6F4F1] text-[#0F4C3A]"
                      : "bg-white text-[#5B646C] hover:bg-[#F1F3F5] hover:text-[#212529]"
                  }`}
                >
                  <Icon className="h-3.5 w-3.5" aria-hidden="true" />
                </button>
              );
            })}
          </div>
        )}

        {primaryActionSlot ? (
          primaryActionSlot
        ) : primaryActionLabel && onPrimaryAction ? (
          (() => {
            const isBack = primaryActionLabel.toLowerCase().startsWith("back");
            const isCreate =
              primaryActionLabel.toLowerCase().startsWith("new ") ||
              primaryActionLabel.toLowerCase().startsWith("create ") ||
              primaryActionLabel.toLowerCase().startsWith("onboard ") ||
              primaryActionLabel.toLowerCase().startsWith("post ");
            return (
              <button
                type="button"
                onClick={onPrimaryAction}
                disabled={primaryActionDisabled}
                className={`inline-flex h-[34px] items-center gap-1.5 rounded-lg px-3.5 text-xs font-semibold transition-colors disabled:cursor-not-allowed disabled:bg-[#CED4DA] disabled:text-[#5B646C] whitespace-nowrap shrink-0 ${
                  isBack
                    ? "border border-[#CED4DA] bg-white text-[#212529] hover:bg-[#F8F9FA] hover:text-[#0F172A]"
                    : "bg-[#0F4C3A] text-white hover:bg-[#0A382A]"
                }`}
              >
                {isBack ? (
                  <ArrowLeft className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
                ) : isCreate ? (
                  <Plus className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
                ) : null}
                <span>{primaryActionLabel}</span>
              </button>
            );
          })()
        ) : null}
      </div>
    </div>
  );
}
