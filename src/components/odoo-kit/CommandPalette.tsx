"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { AnimatePresence, motion } from "motion/react";
import {
  ArrowRight,
  CornerDownLeft,
  PanelRight,
  RefreshCw,
  Search,
  X,
} from "lucide-react";
import { BSS_APPS } from "../bss/bss-directory";
import { IconResolver } from "../IconResolver";

interface CommandEntry {
  readonly id: string;
  readonly label: string;
  readonly subtitle: string;
  readonly iconName: string;
  readonly section: string;
  readonly action: () => void;
}

export interface CommandPaletteProps {
  open: boolean;
  onClose: () => void;
  onOpenInspector: () => void;
  onRefreshHealth?: () => void;
}

export function CommandPalette({
  open,
  onClose,
  onOpenInspector,
  onRefreshHealth,
}: CommandPaletteProps) {
  const router = useRouter();
  const [query, setQuery] = useState("");
  const [activeIndex, setActiveIndex] = useState(0);
  const inputRef = useRef<HTMLInputElement>(null);

  const entries = useMemo<CommandEntry[]>(() => {
    const homeEntry: CommandEntry = {
      id: "home-cockpit",
      label: "Home — Executive Cockpit",
      subtitle: "12-app launcher, live KPIs & role switcher",
      iconName: "LayoutGrid",
      section: "Navigation",
      action: () => {
        router.push("/");
        onClose();
      },
    };

    const navEntries: CommandEntry[] = BSS_APPS.map((app) => ({
      id: app.id,
      label: app.name,
      subtitle: `${app.subtitle} · ${app.standardTag}`,
      iconName: app.iconKey,
      section: "Applications (12)",
      action: () => {
        router.push(app.href);
        onClose();
      },
    }));

    const coreActions: CommandEntry[] = [
      {
        id: "cmd-open-inspector",
        label: "System & Session Inspector",
        subtitle: "Live session status, active branch, and audit chain head",
        iconName: "PanelRight",
        section: "System",
        action: () => {
          onClose();
          onOpenInspector();
        },
      },
    ];

    if (onRefreshHealth) {
      coreActions.push({
        id: "cmd-probe-firestore",
        label: "Verify Database Connection",
        subtitle: "Check online database availability and response time",
        iconName: "RefreshCw",
        section: "System",
        action: () => {
          onClose();
          onRefreshHealth();
        },
      });
    }

    return [homeEntry, ...navEntries, ...coreActions];
  }, [onClose, onOpenInspector, onRefreshHealth, router]);

  const filtered = useMemo(() => {
    const trimmed = query.trim().toLowerCase();
    if (!trimmed) return entries;
    return entries.filter(
      (entry) =>
        entry.label.toLowerCase().includes(trimmed) ||
        entry.subtitle.toLowerCase().includes(trimmed) ||
        entry.section.toLowerCase().includes(trimmed)
    );
  }, [entries, query]);

  useEffect(() => {
    if (open) {
      setQuery("");
      setActiveIndex(0);
      requestAnimationFrame(() => inputRef.current?.focus());
    }
  }, [open]);

  useEffect(() => {
    setActiveIndex(0);
  }, [query]);

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "ArrowDown") {
      e.preventDefault();
      setActiveIndex((prev) =>
        filtered.length === 0 ? 0 : (prev + 1) % filtered.length
      );
    } else if (e.key === "ArrowUp") {
      e.preventDefault();
      setActiveIndex((prev) =>
        filtered.length === 0
          ? 0
          : (prev - 1 + filtered.length) % filtered.length
      );
    } else if (e.key === "Enter") {
      e.preventDefault();
      const target = filtered[activeIndex];
      if (target) {
        target.action();
      }
    } else if (e.key === "Escape") {
      e.preventDefault();
      onClose();
    }
  };

  return (
    <AnimatePresence>
      {open && (
        <>
          <motion.div
            key="cmd-backdrop"
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.14 }}
            onClick={onClose}
            className="fixed inset-0 z-50 bg-[#0b192c]/45 backdrop-blur-[1px]"
            aria-hidden="true"
          />
          <motion.div
            key="cmd-dialog"
            role="dialog"
            aria-modal="true"
            aria-label="Command Palette"
            initial={{ opacity: 0, y: -10, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: -8, scale: 0.98 }}
            transition={{ duration: 0.15, ease: [0.16, 1, 0.3, 1] }}
            onKeyDown={handleKeyDown}
            className="fixed inset-x-4 top-[14vh] z-50 mx-auto max-w-lg overflow-hidden rounded-lg border border-[#dee2e6] bg-white shadow-2xl"
          >
            <div className="flex items-center gap-2.5 border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-3">
              <Search
                className="h-4 w-4 shrink-0 text-[#64748b]"
                aria-hidden="true"
              />
              <input
                ref={inputRef}
                type="text"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                placeholder="Search apps, modules, or core inspector actions..."
                className="w-full bg-transparent text-sm text-[#0f172a] placeholder:text-[#64748b] outline-none"
                aria-label="Filter commands"
              />
              <button
                type="button"
                onClick={onClose}
                aria-label="Close command palette"
                className="rounded p-1 text-[#64748b] hover:bg-[#e7ebed] hover:text-[#0f172a]"
              >
                <X className="h-4 w-4" aria-hidden="true" />
              </button>
            </div>

            <div className="max-h-[340px] overflow-y-auto p-2">
              {filtered.length === 0 ? (
                <div className="px-4 py-8 text-center text-xs text-[#64748b]">
                  No commands match &ldquo;{query}&rdquo;.
                </div>
              ) : (
                <ul role="listbox" className="space-y-0.5">
                  {filtered.map((entry, idx) => {
                    const isActive = idx === activeIndex;
                    return (
                      <li key={entry.id} role="option" aria-selected={isActive}>
                        <button
                          type="button"
                          onClick={entry.action}
                          onMouseEnter={() => setActiveIndex(idx)}
                          className={`flex w-full items-center gap-3 rounded-md px-3 py-2 text-left transition-colors ${
                            isActive
                              ? "bg-[#e6f0ec] text-[#0f4c3a]"
                              : "text-[#0f172a] hover:bg-[#f1f5f9]"
                          }`}
                        >
                          <div
                            className={`flex h-7 w-7 shrink-0 items-center justify-center rounded border ${
                              isActive
                                ? "border-[#0f4c3a]/25 bg-white text-[#0f4c3a]"
                                : "border-[#dee2e6] bg-[#f8f9fa] text-[#334155]"
                            }`}
                          >
                            {entry.id === "cmd-open-inspector" ? (
                              <PanelRight className="h-3.5 w-3.5" aria-hidden="true" />
                            ) : entry.id === "cmd-probe-firestore" ? (
                              <RefreshCw className="h-3.5 w-3.5" aria-hidden="true" />
                            ) : (
                              <IconResolver
                                name={entry.iconName}
                                className="h-3.5 w-3.5"
                              />
                            )}
                          </div>
                          <div className="min-w-0 flex-1">
                            <div className="truncate text-xs font-semibold">
                              {entry.label}
                            </div>
                            <div className="truncate text-[11px] text-[#64748b]">
                              {entry.subtitle}
                            </div>
                          </div>
                          <ArrowRight
                            className={`h-3.5 w-3.5 shrink-0 ${
                              isActive ? "text-[#0f4c3a]" : "text-[#94a3b8]"
                            }`}
                            aria-hidden="true"
                          />
                        </button>
                      </li>
                    );
                  })}
                </ul>
              )}
            </div>

            <div className="flex items-center justify-between border-t border-[#dee2e6] bg-[#f8f9fa] px-4 py-2 text-[11px] text-[#64748b]">
              <div className="flex items-center gap-3">
                <span className="inline-flex items-center gap-1">
                  <kbd className="rounded border border-[#ced4da] bg-white px-1 py-0.5 font-mono text-[10px] text-[#334155]">
                    ↑↓
                  </kbd>
                  navigate
                </span>
                <span className="inline-flex items-center gap-1">
                  <kbd className="inline-flex items-center rounded border border-[#ced4da] bg-white px-1 py-0.5 font-mono text-[10px] text-[#334155]">
                    <CornerDownLeft className="h-2.5 w-2.5" aria-hidden="true" />
                  </kbd>
                  open
                </span>
              </div>
              <div className="flex items-center gap-2">
                <span>
                  <kbd className="rounded border border-[#ced4da] bg-white px-1 py-0.5 font-mono text-[10px] text-[#334155]">
                    Alt+H
                  </kbd>{" "}
                  Home
                </span>
                <span>
                  <kbd className="rounded border border-[#ced4da] bg-white px-1 py-0.5 font-mono text-[10px] text-[#334155]">
                    Esc
                  </kbd>{" "}
                  Close
                </span>
              </div>
            </div>
          </motion.div>
        </>
      )}
    </AnimatePresence>
  );
}
