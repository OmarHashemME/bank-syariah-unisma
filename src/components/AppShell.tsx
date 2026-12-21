"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
  useTransition,
} from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { AnimatePresence, motion } from "motion/react";
import { X } from "lucide-react";
import {
  DEMO_ACTOR_LIST,
  type CoreInspectorSnapshotDto,
  type DemoActorId,
} from "@/lib/registry/app-registry";
import {
  getInspectorSnapshotAction,
  rotateDemoEpochAction,
  switchDemoActorAction,
  switchDemoOfficeAction,
} from "@/app/actions/session-actions";
import {
  CoreInspectorDrawer,
  type FirebaseHealthState,
} from "./CoreInspectorDrawer";
import { IconResolver } from "./IconResolver";
import { ACTIVE_SUBMENU_EVENT } from "./odoo-kit/app-submenus";
import {
  CommandPalette,
  GlobalNavBar,
  type GlobalNavBarActorOption,
} from "./odoo-kit";
import { BssSessionProvider, useBssSession } from "./bss/BssSessionContext";
import { BssProfileModal } from "./bss/BssProfileModal";
import {
  BSS_APPS,
  type BssMalangOffice,
  type BssRoleDefinition,
} from "./bss/bss-directory";

const SHELL_ACTOR_LIST: readonly GlobalNavBarActorOption[] = DEMO_ACTOR_LIST.some(
  (actor) => (actor.id as string) === "auditor_nina"
)
  ? DEMO_ACTOR_LIST
  : [
      ...DEMO_ACTOR_LIST,
      {
        id: "auditor_nina",
        displayName: "Nina Al-Qadri",
        role: "AUDITOR",
        title: "DPS & SKAI Auditor (Read-Only)",
      },
    ];

interface ShellContextValue {
  openInspector: () => void;
  refreshHealthProbe: () => Promise<void>;
  syncKernelPersona: (role: BssRoleDefinition, office: BssMalangOffice) => void;
  health: FirebaseHealthState;
  snapshot: CoreInspectorSnapshotDto;
}

const ShellContext = createContext<ShellContextValue | null>(null);

export function useShellContext(): ShellContextValue {
  const ctx = useContext(ShellContext);
  if (!ctx) {
    throw new Error("useShellContext must be used inside AppShell.");
  }
  return ctx;
}

interface AppShellProps {
  initialSnapshot: CoreInspectorSnapshotDto;
  initialFirestoreConnected: boolean;
  initialHealth?: FirebaseHealthState | null;
  children: React.ReactNode;
}

export function AppShell(props: AppShellProps) {
  return (
    <BssSessionProvider>
      <AppShellInner {...props} />
    </BssSessionProvider>
  );
}

function AppShellInner({
  initialSnapshot,
  initialFirestoreConnected,
  initialHealth = null,
  children,
}: AppShellProps) {
  const pathname = usePathname();
  const router = useRouter();
  const [isPending, startTransition] = useTransition();
  const [isRotating, setIsRotating] = useState(false);
  const rotatingRef = useRef(false);

  const initialKey = `${initialSnapshot.epochId}:${initialSnapshot.actorId}:${initialSnapshot.role}:${initialSnapshot.officeId}:${initialSnapshot.businessDate}:${initialSnapshot.dayStatus}:${initialSnapshot.cobDate}:${initialSnapshot.dateEpoch}:${initialSnapshot.recentJournalCount}:${initialSnapshot.pendingApprovalCount}:${initialSnapshot.lastAuditSeq}:${initialSnapshot.lastAuditHashPrefix}`;
  const [snapshotOverride, setSnapshotOverride] = useState<{
    baseKey: string;
    data: CoreInspectorSnapshotDto;
  } | null>(null);
  const snapshot =
    snapshotOverride && snapshotOverride.baseKey === initialKey
      ? snapshotOverride.data
      : initialSnapshot;

  const [inspectorOpen, setInspectorOpen] = useState(false);
  const [profileOpen, setProfileOpen] = useState(false);
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const { setStep } = useBssSession();
  const [commandPaletteOpen, setCommandPaletteOpen] = useState(false);
  const [sidebarActiveTab, setSidebarActiveTab] = useState<string | null>(null);

  useEffect(() => {
    const onActiveTab = (event: Event) => {
      const next = (event as CustomEvent<unknown>).detail;
      if (typeof next === "string") {
        setSidebarActiveTab(next);
      }
    };
    window.addEventListener(ACTIVE_SUBMENU_EVENT, onActiveTab);
    return () => window.removeEventListener(ACTIVE_SUBMENU_EVENT, onActiveTab);
  }, []);
  const [actionNotice, setActionNotice] = useState<string | null>(null);
  const [health, setHealth] = useState<FirebaseHealthState>(
    initialHealth ?? { status: "loading" }
  );

  const isHome = pathname === "/";

  const fetchFirebaseHealth = useCallback(
    async (): Promise<FirebaseHealthState> => {
      try {
        const res = await fetch("/api/health/firebase", {
          method: "GET",
          cache: "no-store",
        });
        const json = (await res.json()) as Record<string, unknown>;
        if (res.ok && json.ok === true) {
          return {
            status: "ok",
            projectId: String(json.projectId ?? ""),
            databaseId: String(json.databaseId ?? "(default)"),
            credentialSource: String(json.credentialSource ?? ""),
            configSource: String(json.configSource ?? ""),
            latencyMs: Number(json.latencyMs ?? 0),
            firestoreReachable: true,
          };
        }
        return {
          status: "error",
          errorCode: String(json.errorCode ?? "FIREBASE_UNREACHABLE"),
          message: String(
            json.message ?? "Firestore probe returned an error status."
          ),
          remediation: String(
            json.remediation ??
              "Verify Firebase Admin credentials and IAM permissions."
          ),
        };
      } catch (err: unknown) {
        return {
          status: "error",
          errorCode: "FIREBASE_UNREACHABLE",
          message:
            err instanceof Error
              ? err.message
              : "Network error calling /api/health/firebase.",
          remediation:
            "Ensure the Next.js server is running and /api/health/firebase is reachable.",
        };
      }
    },
    []
  );

  const refreshHealthProbe = useCallback(async () => {
    setHealth({ status: "loading" });
    const next = await fetchFirebaseHealth();
    setHealth(next);
  }, [fetchFirebaseHealth]);

  const refreshSnapshot = useCallback(async () => {
    try {
      const result = await getInspectorSnapshotAction();
      if (result.ok) {
        setActionNotice(null);
        setSnapshotOverride({
          baseKey: initialKey,
          data: result.data as CoreInspectorSnapshotDto,
        });
      } else {
        setActionNotice(
          `Snapshot refresh failed (${result.code}): ${result.message}`
        );
      }
    } catch (err: unknown) {
      setActionNotice(
        err instanceof Error
          ? `Snapshot refresh error: ${err.message}`
          : "Network/server error while refreshing inspector snapshot."
      );
    }
  }, [initialKey]);

  const hasInitialHealth = initialHealth !== null;

  useEffect(() => {
    if (hasInitialHealth) return;
    let active = true;
    let retryTimer: ReturnType<typeof setTimeout> | undefined;
    void fetchFirebaseHealth().then((next) => {
      if (!active) return;
      if (next.status === "error" && next.errorCode === "FIREBASE_HEALTH_TIMEOUT") {
        retryTimer = setTimeout(() => {
          void fetchFirebaseHealth().then((retryResult) => {
            if (active) {
              setHealth(retryResult);
            }
          });
        }, 800);
        return;
      }
      setHealth(next);
    });
    return () => {
      active = false;
      if (retryTimer !== undefined) {
        clearTimeout(retryTimer);
      }
    };
  }, [fetchFirebaseHealth, hasInitialHealth]);

  useEffect(() => {
    const handleGlobalKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        setCommandPaletteOpen((prev) => !prev);
      } else if (e.altKey && e.key.toLowerCase() === "h") {
        e.preventDefault();
        router.push("/");
      } else if (e.key === "Escape") {
        if (mobileNavOpen) {
          e.preventDefault();
          setMobileNavOpen(false);
        } else if (inspectorOpen) {
          e.preventDefault();
          setInspectorOpen(false);
        }
      }
    };
    window.addEventListener("keydown", handleGlobalKeyDown);
    return () => window.removeEventListener("keydown", handleGlobalKeyDown);
  }, [inspectorOpen, mobileNavOpen, router]);

  const handleActorChange = useCallback(
    (nextActorId: string) => {
      setActionNotice(null);
      startTransition(async () => {
        try {
          const result = await switchDemoActorAction(nextActorId as DemoActorId);
          if (result.ok) {
            setSnapshotOverride({
              baseKey: initialKey,
              data: {
                ...snapshot,
                actorId: result.data.actorId as DemoActorId,
                role: result.data.role as CoreInspectorSnapshotDto["role"],
                officeId: result.data.officeId,
              },
            });
            router.refresh();
          } else {
            setActionNotice(result.message);
          }
        } catch (err: unknown) {
          setActionNotice(
            err instanceof Error
              ? `Failed to switch actor: ${err.message}`
              : "Network/server error while switching actor."
          );
        }
      });
    },
    [initialKey, router, snapshot]
  );

  const handleOfficeChange = useCallback(
    (nextOfficeId: string) => {
      setActionNotice(null);
      startTransition(async () => {
        try {
          const result = await switchDemoOfficeAction(nextOfficeId);
          if (result.ok) {
            setSnapshotOverride({
              baseKey: initialKey,
              data: {
                ...snapshot,
                actorId: result.data.actorId as DemoActorId,
                role: result.data.role as CoreInspectorSnapshotDto["role"],
                officeId: result.data.officeId,
              },
            });
            router.refresh();
          } else {
            setActionNotice(result.message);
          }
        } catch (err: unknown) {
          setActionNotice(
            err instanceof Error
              ? `Failed to switch office: ${err.message}`
              : "Network/server error while switching office."
          );
        }
      });
    },
    [initialKey, router, snapshot]
  );

  const syncKernelPersona = useCallback(
    (role: BssRoleDefinition, office: BssMalangOffice) => {
      setActionNotice(null);
      startTransition(async () => {
        try {
          const actorRes = await switchDemoActorAction(
            role.kernelActorId as DemoActorId
          );
          const officeRes = await switchDemoOfficeAction(office.kernelOfficeId);
          const finalActor = actorRes.ok
            ? (actorRes.data.actorId as DemoActorId)
            : snapshot.actorId;
          const finalRole = actorRes.ok
            ? (actorRes.data.role as CoreInspectorSnapshotDto["role"])
            : snapshot.role;
          const finalOffice = officeRes.ok
            ? officeRes.data.officeId
            : snapshot.officeId;
          setSnapshotOverride({
            baseKey: initialKey,
            data: {
              ...snapshot,
              actorId: finalActor,
              role: finalRole,
              officeId: finalOffice,
            },
          });
          router.refresh();
        } catch {
          // Non-blocking in offline/local preview mode
        }
      });
    },
    [initialKey, router, snapshot]
  );

  const handleRotateEpoch = useCallback(async () => {
    if (rotatingRef.current) {
      return {
        ok: false,
        message: "Epoch rotation is already in progress.",
      };
    }
    rotatingRef.current = true;
    setIsRotating(true);
    try {
      const result = await rotateDemoEpochAction(snapshot.epochId);
      if (result.ok) {
        await refreshSnapshot();
        router.refresh();
        return {
          ok: true,
          message: `Rotated from ${result.data.previousEpochId} to ${result.data.newEpochId} (business date ${result.data.businessDate}).`,
        };
      }
      return {
        ok: false,
        message: `${result.code}: ${result.message}`,
      };
    } catch (err: unknown) {
      return {
        ok: false,
        message:
          err instanceof Error
            ? `Network/server error during rotation: ${err.message}`
            : "Network/server error during rotation — refresh before retrying.",
      };
    } finally {
      rotatingRef.current = false;
      setIsRotating(false);
    }
  }, [refreshSnapshot, router, snapshot.epochId]);

  const currentActorDescriptor = useMemo<GlobalNavBarActorOption>(
    () =>
      SHELL_ACTOR_LIST.find((a) => a.id === (snapshot.actorId as string)) ?? {
        id: snapshot.actorId,
        displayName: snapshot.actorId,
        role: snapshot.role,
        title:
          (snapshot.role as string) === "AUDITOR"
            ? "DPS & SKAI Auditor"
            : "Operator",
      },
    [snapshot.actorId, snapshot.role]
  );

  const contextValue = useMemo<ShellContextValue>(
    () => ({
      openInspector: () => setInspectorOpen(true),
      refreshHealthProbe,
      syncKernelPersona,
      health,
      snapshot,
    }),
    [health, refreshHealthProbe, snapshot, syncKernelPersona]
  );

  return (
    <ShellContext.Provider value={contextValue}>
      <div className="flex min-h-screen flex-col bg-[#F8F9FA] text-[#212529]">
        <GlobalNavBar
          snapshot={snapshot}
          currentActor={currentActorDescriptor}
          actors={SHELL_ACTOR_LIST}
          health={health}
          initialFirestoreConnected={initialFirestoreConnected}
          isPending={isPending}
          onOpenMobileNav={() => setMobileNavOpen(true)}
          onOpenCommandPalette={() => setCommandPaletteOpen(true)}
          onOpenInspector={() => setInspectorOpen(true)}
          onOpenProfile={() => setProfileOpen(true)}
          onSwitchActor={handleActorChange}
          onSwitchOffice={handleOfficeChange}
          onRotateEpoch={() => setInspectorOpen(true)}
        />

        {actionNotice && (
          <div
            role="alert"
            className="flex items-center justify-between border-b border-[#CB2F2F]/30 bg-[#CB2F2F]/10 px-4 py-2 text-xs text-[#CB2F2F]"
          >
            <span>{actionNotice}</span>
            <button
              type="button"
              onClick={() => setActionNotice(null)}
              className="font-semibold underline"
            >
              Dismiss
            </button>
          </div>
        )}

        {/* Mobile Slide-Over Navigation Drawer */}
        <AnimatePresence>
          {mobileNavOpen && (
            <>
              <motion.div
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                transition={{ duration: 0.16 }}
                onClick={() => setMobileNavOpen(false)}
                className="fixed inset-0 z-40 bg-black/35"
                aria-hidden="true"
              />
              <motion.aside
                role="dialog"
                aria-modal="true"
                aria-label="Mobile Navigation"
                initial={{ x: "-100%" }}
                animate={{ x: 0 }}
                exit={{ x: "-100%" }}
                transition={{ duration: 0.18, ease: [0.16, 1, 0.3, 1] }}
                className="fixed inset-y-0 left-0 z-50 flex w-72 flex-col justify-between border-r border-[#DEE2E6] bg-white text-[#212529] shadow-xl"
              >
                <div className="overflow-y-auto">
                  <div className="flex h-[46px] items-center justify-between border-b border-[#0A382A] bg-[#0F4C3A] px-4 text-white">
                    <span className="font-display text-sm font-bold">
                      Bank Syariah Simulator
                    </span>
                    <button
                      type="button"
                      onClick={() => setMobileNavOpen(false)}
                      aria-label="Close navigation menu"
                      className="flex h-8 w-8 items-center justify-center rounded-md text-white/85 hover:bg-white/10"
                    >
                      <X className="h-4 w-4" aria-hidden="true" />
                    </button>
                  </div>

                  <nav aria-label="BSS Applications" className="space-y-1 px-3 py-4">
                    <Link
                      href="/"
                      onClick={() => setMobileNavOpen(false)}
                      className={`mb-2 flex items-center gap-2.5 rounded-md border px-3 py-2 text-xs font-semibold ${
                        isHome
                          ? "border-[#0F4C3A]/30 bg-[#E6F4F1] text-[#0F4C3A]"
                          : "border-[#DEE2E6] bg-[#F8F9FA] text-[#212529] hover:border-[#0F4C3A]/40 hover:bg-[#E6F4F1]/60"
                      }`}
                    >
                      <IconResolver name="LayoutGrid" className="h-4 w-4 shrink-0 text-[#0F4C3A]" />
                      <span>Home — Executive Cockpit</span>
                    </Link>
                    <div className="px-3 pb-1 text-[11px] font-semibold uppercase tracking-wider text-[#5B646C]">
                      Applications (12)
                    </div>
                    {BSS_APPS.map((app) => {
                      const baseHref = app.href.split("?")[0];
                      const active = pathname.startsWith("/apps/reports")
                        ? app.id === (sidebarActiveTab === "par_aging" ? "risk" : "reports")
                        : pathname.startsWith("/apps/governance")
                          ? app.id === (sidebarActiveTab === "AUDIT" ? "dps" : "governance")
                          : baseHref !== "/" && pathname.startsWith(baseHref);
                      return (
                        <Link
                          key={app.id}
                          href={app.href}
                          onClick={() => setMobileNavOpen(false)}
                          className={`flex items-center gap-2.5 rounded-md px-3 py-2 text-xs font-medium ${
                            active
                              ? "bg-[#E6F4F1] font-semibold text-[#0F4C3A]"
                              : "text-[#495057] hover:bg-[#F1F3F5] hover:text-black"
                          }`}
                        >
                          <IconResolver
                            name={app.iconKey}
                            className="h-4 w-4 shrink-0"
                          />
                          <span>{app.name}</span>
                        </Link>
                      );
                    })}
                  </nav>
                </div>

                <div className="border-t border-[#DEE2E6] bg-[#F8F9FA] px-4 py-3 text-xs text-[#5B646C]">
                  <div className="font-semibold text-black">
                    Bank Syariah Unisma
                  </div>
                  <div className="mt-0.5 text-[11px] text-[#5B646C]">
                    Lab Perbankan Syariah · UNISMA
                  </div>
                </div>
              </motion.aside>
            </>
          )}
        </AnimatePresence>

        {/* Main Viewport — Clean Odoo 19 #F8F9FA Light Canvas Everywhere */}
        <main className="flex-1 overflow-x-clip bg-[#F8F9FA]">
          <motion.div
            key={pathname}
            initial={{ opacity: 0, y: 4 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.14, ease: [0.16, 1, 0.3, 1] }}
            className={
              isHome
                ? "mx-auto w-full max-w-[1080px] px-4 py-5 sm:px-6"
                : "w-full pb-6"
            }
          >
            {children}
          </motion.div>
        </main>

        <CommandPalette
          open={commandPaletteOpen}
          onClose={() => setCommandPaletteOpen(false)}
          onOpenInspector={() => setInspectorOpen(true)}
          onRefreshHealth={() => void refreshHealthProbe()}
        />

        <BssProfileModal
          open={profileOpen}
          onClose={() => setProfileOpen(false)}
          onSwitchRole={() => {
            setStep("roles");
            if (!isHome) router.push("/");
          }}
        />

        <CoreInspectorDrawer
          open={inspectorOpen}
          onClose={() => setInspectorOpen(false)}
          snapshot={snapshot}
          health={health}
          onRefreshProbe={refreshHealthProbe}
          onRefreshSnapshot={refreshSnapshot}
          onRotateEpoch={handleRotateEpoch}
          isBusy={isPending || isRotating}
        />
      </div>
    </ShellContext.Provider>
  );
}
