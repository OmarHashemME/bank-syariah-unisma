"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import {
  Bell,
  Building2,
  ChevronDown,
  Command,
  Grid3x3,
  LogOut,
  Menu,
  PanelRight,
  RotateCcw,
  User,
  UserCog,
} from "lucide-react";
import {
  type CoreInspectorSnapshotDto,
} from "@/lib/registry/app-registry";
import type { FirebaseHealthState } from "../CoreInspectorDrawer";
import { WibClock } from "../bss/WibClock";
import { useBssSession } from "../bss/BssSessionContext";
import { BSS_APPS } from "../bss/bss-directory";
import {
  ACTIVE_SUBMENU_EVENT,
  dispatchSelectAppSubMenu,
  getSubMenusForPathname,
} from "./app-submenus";

export interface GlobalNavBarActorOption {
  readonly id: string;
  readonly displayName: string;
  readonly role: string;
  readonly title: string;
}

export interface GlobalNavBarProps {
  snapshot: CoreInspectorSnapshotDto;
  currentActor: GlobalNavBarActorOption;
  actors: readonly GlobalNavBarActorOption[];
  health: FirebaseHealthState;
  initialFirestoreConnected: boolean;
  isPending: boolean;
  onOpenMobileNav: () => void;
  onOpenCommandPalette: () => void;
  onOpenInspector: () => void;
  onOpenProfile: () => void;
  onSwitchActor: (actorId: string) => void;
  onSwitchOffice: (officeId: string) => void;
  onRotateEpoch: () => void;
}

export function GlobalNavBar({
  snapshot,
  currentActor,
  isPending,
  onOpenMobileNav,
  onOpenCommandPalette,
  onOpenInspector,
  onOpenProfile,
  onRotateEpoch,
}: GlobalNavBarProps) {
  const pathname = usePathname();
  const router = useRouter();
  const [userMenuOpen, setUserMenuOpen] = useState(false);
  const menuRef = useRef<HTMLDivElement>(null);
  const { state, activeRole, activeOffice, setStep, signOut } = useBssSession();

  const subMenus = getSubMenusForPathname(pathname);
  const [activeSubMenuId, setActiveSubMenuId] = useState<string | null>(
    subMenus[0]?.id ?? null
  );

  useEffect(() => {
    setActiveSubMenuId(subMenus[0]?.id ?? null);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pathname]);

  useEffect(() => {
    const onActiveTab = (event: Event) => {
      const next = (event as CustomEvent<unknown>).detail;
      if (typeof next === "string") {
        setActiveSubMenuId(next);
      }
    };
    window.addEventListener(ACTIVE_SUBMENU_EVENT, onActiveTab);
    return () => window.removeEventListener(ACTIVE_SUBMENU_EVENT, onActiveTab);
  }, []);

  useEffect(() => {
    const handleClickOutside = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        setUserMenuOpen(false);
      }
    };
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setUserMenuOpen(false);
      }
    };
    if (userMenuOpen) {
      document.addEventListener("mousedown", handleClickOutside);
      document.addEventListener("keydown", handleKeyDown);
    }
    return () => {
      document.removeEventListener("mousedown", handleClickOutside);
      document.removeEventListener("keydown", handleKeyDown);
    };
  }, [userMenuOpen]);

  const isHome = pathname === "/";
  const activeApp = isHome
    ? undefined
    : pathname.startsWith("/apps/reports")
      ? BSS_APPS.find(
          (app) => app.id === (activeSubMenuId === "par_aging" ? "risk" : "reports")
        )
      : pathname.startsWith("/apps/governance")
        ? BSS_APPS.find(
            (app) => app.id === (activeSubMenuId === "AUDIT" ? "dps" : "governance")
          )
        : BSS_APPS.find((app) => {
            const baseHref = app.href.split("?")[0];
            return baseHref !== "/" && pathname.startsWith(baseHref);
          });

  const initials = (state.fullName || currentActor.displayName || "BS")
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase() ?? "")
    .join("");

  return (
    <header className="sticky top-0 z-30 flex h-[46px] w-full items-center justify-between gap-2 border-b border-[#0A382A] bg-[#0F4C3A] px-3 text-white lg:px-4">
      {/* Left: Mobile Drawer Trigger, 9-dots Home Menu, BSS Brand & Isolated App Nav */}
      <div className="flex min-w-0 flex-1 items-center gap-1.5 overflow-hidden">
        <button
          type="button"
          onClick={onOpenMobileNav}
          aria-label="Open applications sidebar"
          title="Applications Sidebar"
          className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md text-white/90 transition-colors hover:bg-white/15 hover:text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A]"
        >
          <Menu className="h-4 w-4" aria-hidden="true" />
        </button>

        <Link
          href="/"
          title="BSS Home (Alt+H)"
          aria-label="BSS Home (Alt+H)"
          className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md text-white/90 transition-colors hover:bg-white/10 hover:text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A]"
        >
          <Grid3x3 className="h-4 w-4" aria-hidden="true" />
        </Link>

        <Link
          href={activeApp?.href.split("?")[0] ?? "/"}
          onClick={(e) => {
            if (!isHome && subMenus.length > 0 && activeApp && pathname === activeApp.href.split("?")[0]) {
              e.preventDefault();
              setActiveSubMenuId(subMenus[0].id);
              dispatchSelectAppSubMenu(subMenus[0].id);
            }
          }}
          className="flex shrink-0 items-center gap-2 truncate whitespace-nowrap rounded px-1 font-display text-[14px] font-bold tracking-tight text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A]"
        >
          <span>{activeApp ? activeApp.name : "Bank Syariah Simulator"}</span>
          {!activeApp && (
            <span className="rounded bg-white/15 px-1.5 py-0.5 font-mono text-[10px] font-semibold tracking-wider text-[#D1FAE5]">
              BSS
            </span>
          )}
        </Link>

        {/* Odoo 19 Contextual Sub-Menus: ONLY the active app's own sections */}
        {!isHome && subMenus.length > 0 && (
          <>
            <span
              aria-hidden="true"
              className="mx-1 hidden h-4 w-px shrink-0 bg-white/20 lg:block"
            />
            <nav
              aria-label="Module sections"
              className="o_menu_sections hidden items-center gap-0.5 lg:flex"
            >
              {subMenus.map((item) => {
                const active = activeSubMenuId === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      setActiveSubMenuId(item.id);
                      dispatchSelectAppSubMenu(item.id);
                    }}
                    className={`shrink-0 whitespace-nowrap rounded px-2 py-1 text-[12px] font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A] ${
                      active
                        ? "bg-white/20 font-semibold text-white shadow-[inset_0_-2px_0_#A7F3D0]"
                        : "text-white/80 hover:bg-white/10 hover:text-white"
                    }`}
                  >
                    {item.label}
                  </button>
                );
              })}
            </nav>
          </>
        )}
      </div>

      {/* Right: .o_menu_systray — Calm Minimalist Odoo 19 Chrome */}
      <div className="o_menu_systray flex shrink-0 items-center gap-1">
        <div className={isHome ? "hidden lg:inline-flex" : "hidden 2xl:inline-flex"}>
          <WibClock />
        </div>

        {state.signedIn && (
          <button
            type="button"
            onClick={() => {
              setStep("roles");
              if (!isHome) router.push("/");
            }}
            title={`Switch Malang Branch / Role (${activeOffice.name} · ${activeOffice.bwmpTier})`}
            className="hidden h-7 max-w-[140px] items-center gap-1 rounded px-2 text-[11.5px] font-medium text-white/85 transition-colors hover:bg-white/10 hover:text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A] md:inline-flex"
          >
            <Building2 className="h-3.5 w-3.5 shrink-0 text-[#A7F3D0]" aria-hidden="true" />
            <span className={isHome ? "truncate" : "hidden truncate xl:inline"}>
              {activeOffice.shortName.replace("KCP ", "").replace("KC ", "")}
            </span>
          </button>
        )}

        {/* Command Palette Trigger */}
        <button
          type="button"
          onClick={onOpenCommandPalette}
          aria-label="Open Command Palette (Ctrl+K)"
          title="Search (Ctrl+K)"
          className={`inline-flex h-7 items-center justify-center gap-1.5 rounded text-[11.5px] font-medium text-white/85 transition-colors hover:bg-white/10 hover:text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A] whitespace-nowrap shrink-0 ${
            isHome ? "border border-white/20 bg-white/10 px-2.5" : "w-7"
          }`}
        >
          <Command className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
          {isHome && <span className="hidden sm:inline">Search</span>}
          {isHome && (
            <kbd className="hidden rounded bg-black/25 px-1 font-mono text-[10px] text-white/85 md:inline">
              Ctrl+K
            </kbd>
          )}
        </button>

        {/* Pending Approvals Bell */}
        <Link
          href="/apps/governance?tab=QUEUE"
          title="Pending Komite & Four-Eyes Approvals"
          aria-label={`${snapshot.pendingApprovalCount} pending approvals`}
          className="relative inline-flex h-7 w-7 shrink-0 items-center justify-center rounded text-white/85 transition-colors hover:bg-white/10 hover:text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A]"
        >
          <Bell className="h-3.5 w-3.5" aria-hidden="true" />
          {snapshot.pendingApprovalCount > 0 && (
            <span className="absolute -right-0.5 -top-0.5 inline-flex h-3.5 min-w-[14px] items-center justify-center rounded-full bg-[#CB2F2F] px-1 font-mono text-[9.5px] font-bold leading-none text-white mizan-tabular">
              {snapshot.pendingApprovalCount}
            </span>
          )}
        </Link>

        {/* Clean Borderless .o_user_menu */}
        <div ref={menuRef} className="o_user_menu relative shrink-0 pl-0.5">
          {state.signedIn ? (
            <button
              type="button"
              onClick={() => setUserMenuOpen((prev) => !prev)}
              aria-expanded={userMenuOpen}
              aria-haspopup="menu"
              title={`${state.fullName || currentActor.displayName} (${activeRole.name})`}
              className="inline-flex h-7 items-center gap-1.5 rounded pl-1 pr-1.5 text-[11.5px] font-medium text-white/95 transition-colors hover:bg-white/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-1 focus-visible:ring-offset-[#0F4C3A] whitespace-nowrap"
            >
              <span className="flex h-5 w-5 items-center justify-center rounded-full bg-white text-[10px] font-bold text-[#0F4C3A]">
                {initials}
              </span>
              <span className={isHome ? "hidden max-w-[115px] truncate sm:inline" : "hidden max-w-[95px] truncate 2xl:inline"}>
                {state.fullName || currentActor.displayName}
              </span>
              <span className="rounded bg-black/25 px-1.5 py-0.5 font-mono text-[9.5px] font-semibold uppercase tracking-wide text-[#D1FAE5]">
                {activeRole.code}
              </span>
              <ChevronDown className="h-3 w-3 shrink-0 opacity-75" aria-hidden="true" />
            </button>
          ) : (
            <button
              type="button"
              onClick={() => {
                setStep("signin");
                if (!isHome) router.push("/");
              }}
              className="inline-flex h-7 items-center gap-1.5 rounded-full bg-white px-3 text-[11px] font-semibold text-[#0F4C3A] transition-colors hover:bg-[#E6F4F1] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/90 focus-visible:ring-offset-2 focus-visible:ring-offset-[#0F4C3A] whitespace-nowrap"
            >
              Sign In
            </button>
          )}

          {userMenuOpen && state.signedIn && (
            <div
              role="menu"
              aria-label="BSS Role & Session Menu"
              className="absolute right-0 mt-1.5 w-72 overflow-hidden rounded-lg border border-[#DEE2E6] bg-white text-[#212529] shadow-lg z-50"
            >
              <div className="border-b border-[#DEE2E6] bg-[#F8F9FA] px-3.5 py-2.5">
                <div className="truncate text-xs font-semibold text-black">
                  {state.fullName || currentActor.displayName}
                </div>
                <div className="truncate font-mono text-[10.5px] text-[#5B646C]">
                  {state.email}
                </div>
                <div className="mt-1.5 flex flex-wrap items-center gap-1.5">
                  <span className="rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-2 py-0.5 text-[10px] font-semibold text-[#0A5C56]">
                    {activeRole.name}
                  </span>
                  <span className="rounded-full border border-[#DEE2E6] bg-white px-2 py-0.5 font-mono text-[10px] text-[#495057]">
                    {activeOffice.code}
                  </span>
                </div>
              </div>

              <div className="p-1.5 space-y-0.5">
                <button
                  type="button"
                  role="menuitem"
                  onClick={() => {
                    setUserMenuOpen(false);
                    onOpenProfile();
                  }}
                  className="flex w-full items-center gap-2 rounded px-2.5 py-2 text-xs font-medium text-[#212529] hover:bg-[#F1F3F5] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#0F4C3A]"
                >
                  <User className="h-3.5 w-3.5 text-[#0F4C3A]" aria-hidden="true" />
                  <span>My Profile &amp; Authority</span>
                </button>

                <button
                  type="button"
                  role="menuitem"
                  disabled={isPending}
                  onClick={() => {
                    setUserMenuOpen(false);
                    setStep("roles");
                    if (!isHome) router.push("/");
                  }}
                  className="flex w-full items-center gap-2 rounded px-2.5 py-2 text-xs font-medium text-[#212529] hover:bg-[#F1F3F5] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#0F4C3A]"
                >
                  <UserCog className="h-3.5 w-3.5 text-[#0F4C3A]" aria-hidden="true" />
                  <span>Switch Role &amp; Malang Branch</span>
                </button>

                <button
                  type="button"
                  role="menuitem"
                  onClick={() => {
                    setUserMenuOpen(false);
                    onOpenInspector();
                  }}
                  className="flex w-full items-center gap-2 rounded px-2.5 py-2 text-xs font-medium text-[#212529] hover:bg-[#F1F3F5] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#0F4C3A]"
                >
                  <PanelRight className="h-3.5 w-3.5 text-[#0A5C56]" aria-hidden="true" />
                  <span>System &amp; Session Inspector</span>
                </button>
              </div>

              <div className="border-t border-[#DEE2E6] p-1.5">
                <button
                  type="button"
                  role="menuitem"
                  onClick={() => {
                    setUserMenuOpen(false);
                    signOut();
                    if (!isHome) router.push("/");
                  }}
                  className="flex w-full items-center gap-2 rounded px-2.5 py-2 text-xs font-semibold text-[#CB2F2F] hover:bg-[#CB2F2F]/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#CB2F2F]"
                >
                  <LogOut className="h-3.5 w-3.5" aria-hidden="true" />
                  <span>Sign Out</span>
                </button>
              </div>
            </div>
          )}
        </div>
      </div>
    </header>
  );
}
