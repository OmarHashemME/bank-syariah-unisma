"use client";

import { useEffect } from "react";

export interface AppSubMenuItem {
  readonly id: string;
  readonly label: string;
}

/**
 * Odoo 19 Contextual Top Navbar Sub-Menus per Active App Route.
 * Global app switching lives in the permanent left sidebar (≡) and 9-dots Home Grid.
 * The top bar displays ONLY the active app's own internal sections.
 */
export const APP_SUBMENUS_BY_ROUTE: Readonly<Record<string, readonly AppSubMenuItem[]>> = {
  "/apps/murabaha": [
    { id: "murabaha_overview", label: "Overview" },
    { id: "murabaha_portfolio", label: "Contracts" },
    { id: "murabaha_origination", label: "Origination" },
    { id: "murabaha_repayment", label: "Repayment" },
    { id: "murabaha_ibra_reversal", label: "Ibra'" },
    { id: "murabaha_accruals_overdue", label: "Accruals" },
    { id: "murabaha_par_recovery", label: "PAR" },
    { id: "murabaha_sharia", label: "Sharia & Fatwa" },
  ],
  "/apps/salam": [
    { id: "salam_overview", label: "Overview" },
    { id: "salam_advance_delivery", label: "Advance & Delivery" },
    { id: "salam_lifecycle", label: "Spot Sales & Default" },
    { id: "salam_sharia", label: "Sharia & Fatwa" },
  ],
  "/apps/contracts": [
    { id: "murabaha_overview", label: "Overview" },
    { id: "murabaha_origination", label: "Murabaha" },
    { id: "murabaha_repayment", label: "Repayment" },
    { id: "salam_overview", label: "Salam" },
    { id: "murabaha_portfolio", label: "Contracts" },
  ],
  "/apps/deposits": [
    { id: "overview", label: "Overview" },
    { id: "deposits", label: "Accounts" },
    { id: "holds", label: "Holds & Escrow" },
    { id: "vault_teller", label: "Vault & Teller" },
  ],
  "/apps/procurement": [
    { id: "overview", label: "Overview" },
    { id: "pos", label: "Purchase Orders" },
    { id: "grn", label: "Goods Receipt" },
    { id: "lots", label: "Owned Lots" },
  ],
  "/apps/parties": [
    { id: "overview", label: "Overview" },
    { id: "offices", label: "Malang Offices" },
    { id: "clients", label: "Clients (KYC)" },
    { id: "suppliers", label: "Suppliers" },
  ],
  "/apps/products": [
    { id: "OVERVIEW", label: "Overview" },
    { id: "CATALOG", label: "Catalog" },
    { id: "EDITOR", label: "GL Editor" },
    { id: "SIMULATOR", label: "Simulator" },
  ],
  "/apps/pools": [
    { id: "OVERVIEW", label: "Overview" },
    { id: "POSITIONS", label: "Positions" },
    { id: "HAMILTON", label: "Hamilton Engine" },
    { id: "SETTLEMENT", label: "Settlements" },
  ],
  "/apps/ledger": [
    { id: "OVERVIEW", label: "Overview" },
    { id: "COA", label: "Chart of Accounts" },
    { id: "POSTER", label: "Post Journal" },
    { id: "REGISTER", label: "Journal Register" },
  ],
  "/apps/governance": [
    { id: "OVERVIEW", label: "Overview" },
    { id: "QUEUE", label: "4-Eyes Queue" },
    { id: "AUDIT", label: "Audit Chain" },
    { id: "COB", label: "COB / EOD" },
    { id: "CLOSURES", label: "GL Closures" },
    { id: "POLICIES", label: "Policies" },
  ],
  "/apps/reports": [
    { id: "overview", label: "Overview" },
    { id: "reconciliation", label: "Reconciliation" },
    { id: "trial_balance", label: "Trial Balance" },
    { id: "balance_sheet", label: "Balance Sheet" },
    { id: "income_statement", label: "Income" },
    { id: "par_aging", label: "PAR Aging" },
    { id: "golden_vectors", label: "58 Vectors" },
  ],
} as const;

export const SELECT_SUBMENU_EVENT = "bss:select-tab";
export const ACTIVE_SUBMENU_EVENT = "bss:active-tab";

export function getSubMenusForPathname(pathname: string): readonly AppSubMenuItem[] {
  const match = Object.keys(APP_SUBMENUS_BY_ROUTE)
    .sort((a, b) => b.length - a.length)
    .find((route) => pathname === route || pathname.startsWith(`${route}/`));
  return match ? APP_SUBMENUS_BY_ROUTE[match] : [];
}

export function dispatchSelectAppSubMenu(tabId: string): void {
  if (typeof window !== "undefined") {
    window.dispatchEvent(
      new CustomEvent<string>(SELECT_SUBMENU_EVENT, { detail: tabId })
    );
  }
}

/**
 * Two-way sync between a workbench's internal `activeTab` state and the
 * Odoo 19 contextual sub-menus displayed in GlobalNavBar.
 */
export function useSyncAppSubMenu<T extends string>(
  activeTab: T,
  setActiveTab: (tab: T) => void,
  allowedTabs?: readonly T[]
): void {
  useEffect(() => {
    const onSelect = (event: Event) => {
      const next = (event as CustomEvent<unknown>).detail;
      if (typeof next !== "string") return;
      if (allowedTabs && !allowedTabs.includes(next as T)) return;
      setActiveTab(next as T);
    };
    window.addEventListener(SELECT_SUBMENU_EVENT, onSelect);
    return () => window.removeEventListener(SELECT_SUBMENU_EVENT, onSelect);
  }, [setActiveTab, allowedTabs]);

  useEffect(() => {
    window.dispatchEvent(
      new CustomEvent<string>(ACTIVE_SUBMENU_EVENT, { detail: activeTab })
    );
  }, [activeTab]);
}
