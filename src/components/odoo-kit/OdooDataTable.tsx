"use client";

import type { ReactNode } from "react";
import type { AssetTotalSummary, DataTableColumn } from "./types";
import { AssetUnitBadge } from "./StatusBadge";

export interface OdooDataTableProps<T> {
  columns: readonly DataTableColumn<T>[];
  rows: readonly T[];
  rowKey: (row: T, index: number) => string;
  onRowClick?: (row: T) => void;
  selectedRowKey?: string | null;
  emptyTitle?: string;
  emptyDescription?: string;
  emptyAction?: ReactNode;
  totals?: readonly AssetTotalSummary[];
  maxHeightClass?: string;
  className?: string;
  caption?: string;
}

/**
 * High-density Odoo 19 financial data table:
 * - 40px sticky thead (#f8f9fa / #e7ebed)
 * - 40px single-line rows with hover:bg-[#f1f5f9]
 * - Tabular right-aligned LTR numeric columns
 * - 37.5px sticky tfoot with asset-segregated totals (NEVER mixes USD + GOLD_G + SPEC_UNIT)
 */
export function OdooDataTable<T>({
  columns,
  rows,
  rowKey,
  onRowClick,
  selectedRowKey,
  emptyTitle = "No records found",
  emptyDescription = "Adjust your search or create a new record to get started.",
  emptyAction,
  totals,
  maxHeightClass = "max-h-[620px]",
  className = "",
  caption,
}: OdooDataTableProps<T>) {
  return (
    <div
      className={`overflow-hidden rounded-lg border border-[#dee2e6] bg-white ${className}`}
    >
      <div className={`overflow-x-auto overflow-y-auto ${maxHeightClass}`}>
        <table className="w-full border-collapse text-left text-[13px]">
          {caption && <caption className="sr-only">{caption}</caption>}
          <thead className="sticky top-0 z-10 bg-[#f8f9fa] shadow-[inset_0_-1px_0_#dee2e6]">
            <tr className="h-[40px]">
              {columns.map((col) => {
                const align = col.numeric ? "right" : (col.align ?? "left");
                const alignClass =
                  align === "right"
                    ? "text-right"
                    : align === "center"
                      ? "text-center"
                      : "text-left";
                return (
                  <th
                    key={col.key}
                    scope="col"
                    style={col.width ? { width: col.width } : undefined}
                    className={`h-[40px] whitespace-nowrap px-3 text-[11px] font-semibold uppercase tracking-wider text-[#334155] ${alignClass} ${col.headerClassName ?? ""}`}
                  >
                    {col.header}
                  </th>
                );
              })}
            </tr>
          </thead>

          <tbody className="divide-y divide-[#dee2e6]">
            {rows.length === 0 ? (
              <tr>
                <td
                  colSpan={columns.length}
                  className="px-6 py-12 text-center"
                >
                  <p className="text-sm font-semibold text-[#0f172a]">
                    {emptyTitle}
                  </p>
                  <p className="mt-1 text-xs text-[#64748b]">
                    {emptyDescription}
                  </p>
                  {emptyAction && <div className="mt-4">{emptyAction}</div>}
                </td>
              </tr>
            ) : (
              rows.map((row, idx) => {
                const key = rowKey(row, idx);
                const selected = selectedRowKey === key;
                return (
                  <tr
                    key={key}
                    onClick={onRowClick ? () => onRowClick(row) : undefined}
                    className={`h-[40px] transition-colors ${
                      onRowClick ? "cursor-pointer" : ""
                    } ${
                      selected
                        ? "bg-[#e6f0ec]/70"
                        : "bg-white hover:bg-[#f1f5f9]"
                    }`}
                  >
                    {columns.map((col) => {
                      const align = col.numeric
                        ? "right"
                        : (col.align ?? "left");
                      const alignClass =
                        align === "right"
                          ? "text-right"
                          : align === "center"
                            ? "text-center"
                            : "text-left";
                      const numClass = col.numeric
                        ? "font-mono mizan-tabular"
                        : "";
                      const goldClass = col.isGoldCustody
                        ? "text-[#8a5a00] font-semibold"
                        : "text-[#0f172a]";

                      return (
                        <td
                          key={col.key}
                          dir={col.numeric ? "ltr" : undefined}
                          className={`h-[40px] whitespace-nowrap px-3 ${alignClass} ${numClass} ${goldClass} ${col.className ?? ""}`}
                        >
                          {col.render(row, idx)}
                        </td>
                      );
                    })}
                  </tr>
                );
              })
            )}
          </tbody>

          {totals && totals.length > 0 && (
            <tfoot className="sticky bottom-0 z-10 bg-[#e7ebed] shadow-[inset_0_1px_0_#dee2e6]">
              <tr className="h-[37.5px]">
                <td colSpan={columns.length} className="px-3 py-1.5">
                  <div className="flex flex-wrap items-center justify-end gap-4">
                    <span className="mr-auto text-[10px] font-semibold uppercase tracking-wider text-[#334155]">
                      Asset-Segregated Totals ({rows.length}{" "}
                      {rows.length === 1 ? "row" : "rows"})
                    </span>
                    {totals.map((total, idx) => {
                      const isGold =
                        total.assetCode.trim().toUpperCase() === "GOLD_G";
                      return (
                        <div
                          key={`${total.assetCode}-${idx}`}
                          className={`inline-flex items-center gap-1.5 rounded px-2 py-0.5 text-xs ${
                            isGold
                              ? "bg-[rgba(180,130,44,0.14)] text-[#8a5a00] border border-[rgba(180,130,44,0.35)]"
                              : "bg-white text-[#0f172a] border border-[#dee2e6]"
                          }`}
                        >
                          <AssetUnitBadge assetCode={total.assetCode} />
                          {total.label && (
                            <span className="text-[11px] opacity-80">
                              {total.label}:
                            </span>
                          )}
                          <span
                            dir="ltr"
                            className="font-mono font-semibold mizan-tabular"
                          >
                            {total.formattedValue}
                          </span>
                          {total.count !== undefined && (
                            <span className="font-mono text-[10px] opacity-70 mizan-tabular">
                              ({total.count})
                            </span>
                          )}
                        </div>
                      );
                    })}
                  </div>
                </td>
              </tr>
            </tfoot>
          )}
        </table>
      </div>
    </div>
  );
}
