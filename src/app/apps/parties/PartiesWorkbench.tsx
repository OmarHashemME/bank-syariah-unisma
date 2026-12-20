"use client";

import { useEffect, useMemo, useRef, useState, useTransition } from "react";
import { motion } from "motion/react";
import {
  AlertTriangle,
  ArrowRight,
  Building2,
  CheckCircle2,
  GitBranch,
  History,
  LayoutDashboard,
  Plus,
  RefreshCw,
  Scale,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
  Truck,
  UserCheck,
  Users,
} from "lucide-react";
import { BssMalangOfficesBanner } from "@/components/bss/BssDomainBanners";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import { formatMinor } from "@/lib/money";
import {
  createOfficeAction,
  createPartyAction,
  createSupplierAction,
  getPartiesWorkbenchDataAction,
  getUnifiedExposureAction,
  seedDefaultOfficesAction,
  transitionPartyStatusAction,
  verifySupplierAction,
} from "./actions";

export interface OfficeDto {
  officeId: string;
  numericId: number;
  code: string;
  name: string;
  parentOfficeId: string | null;
  hierarchy: string;
  depth: number;
  openingDate: string;
  status: "ACTIVE" | "CLOSED";
  singleObligorLimitMinor: string;
  createdByUserId: string;
  createdAtUtc: string;
  updatedAtUtc: string;
  version: number;
}

export interface PartyStatusAuditDto {
  fromStatus: string | null;
  toStatus: string;
  reason: string;
  changedByUserId: string;
  changedAtUtc: string;
}

export interface SupplierProfileDto {
  verificationStatus: "UNVERIFIED" | "VERIFIED" | "SUSPENDED" | "BLACKLISTED";
  tradeLicenseRef: string;
  settlementBankRef: string;
  allowedCommodityCategories: string[];
  verifiedByUserId: string | null;
  verifiedAtUtc: string | null;
  verificationNotes: string | null;
}

export interface PartyDto {
  partyId: string;
  officeId: string;
  officeHierarchy: string;
  partyType: "CUSTOMER" | "SUPPLIER" | "INVESTOR" | "STAFF";
  legalName: string;
  taxOrIdRef: string;
  solvencyStatus: "SOLVENT" | "INSOLVENT_DISTRESSED";
  kycStatus: "PENDING" | "ACTIVE" | "ON_HOLD" | "CLOSED" | "BLACKLISTED";
  singleObligorOverrideLimitMinor: string | null;
  supplierProfile: SupplierProfileDto | null;
  statusHistory: PartyStatusAuditDto[];
  createdByUserId: string;
  createdAtUtc: string;
  updatedAtUtc: string;
  version: number;
}

export interface UnifiedExposureDto {
  partyId: string;
  officeScopeMode: "EXACT_OFFICE" | "OFFICE_SUBTREE" | "INSTITUTION_WIDE";
  scopeOfficeId: string | null;
  scopeHierarchy: string | null;
  murabahaPrincipalMinor: string;
  murabahaDeferredMarginMinor: string;
  tawidhReceivableMinor: string;
  salamAdvanceMinor: string;
  totalActiveExposureMinor: string;
  proposedAdditionalMinor: string;
  projectedTotalExposureMinor: string;
  effectiveLimitMinor: string;
  remainingHeadroomMinor: string;
  isLimitExceeded: boolean;
  activeMurabahaCount: number;
  activeSalamCount: number;
  activeDepositCount: number;
}

export interface PartiesWorkbenchState {
  tenantId: string;
  epochId: string;
  officeId: string;
  actorId: string;
  role: string;
  businessDate: string;
  dayStatus: string;
  offices: OfficeDto[];
  parties: PartyDto[];
}

interface PartiesWorkbenchProps {
  initialData: PartiesWorkbenchState;
  initialError: string | null;
}

type ActiveTab = "overview" | "offices" | "clients" | "suppliers";

interface FeedbackBanner {
  tone: "success" | "error";
  code?: string;
  message: string;
}

function formatUsdPlain(minorStr: string): string {
  return formatMinor(BigInt(minorStr || "0"), "USD");
}

function kycStatusStyles(status: PartyDto["kycStatus"]): string {
  switch (status) {
    case "ACTIVE":
      return "bg-emerald-50 text-emerald-800 border-emerald-200";
    case "PENDING":
      return "bg-amber-50 text-amber-800 border-amber-200";
    case "ON_HOLD":
      return "bg-orange-50 text-orange-800 border-orange-200";
    case "CLOSED":
      return "bg-slate-100 text-slate-700 border-slate-300";
    case "BLACKLISTED":
      return "bg-rose-50 text-rose-800 border-rose-200";
  }
}

function supplierVerifStyles(
  status: SupplierProfileDto["verificationStatus"]
): string {
  switch (status) {
    case "VERIFIED":
      return "bg-emerald-50 text-emerald-800 border-emerald-200";
    case "UNVERIFIED":
      return "bg-amber-50 text-amber-800 border-amber-200";
    case "SUSPENDED":
      return "bg-orange-50 text-orange-800 border-orange-200";
    case "BLACKLISTED":
      return "bg-rose-50 text-rose-800 border-rose-200";
  }
}

export function PartiesWorkbench({
  initialData,
  initialError,
}: PartiesWorkbenchProps) {
  const [data, setData] = useState<PartiesWorkbenchState>(initialData);
  const [activeTab, setActiveTab] = useState<ActiveTab>("overview");
  useSyncAppSubMenu(activeTab, setActiveTab);
  const [feedback, setFeedback] = useState<FeedbackBanner | null>(
    initialError ? { tone: "error", message: initialError } : null
  );
  const inFlightRef = useRef(false);
  const [isPending, startTransition] = useTransition();

  // Office Creation Form
  const [officeIdInput, setOfficeIdInput] = useState("SUB-003");
  const [officeNameInput, setOfficeNameInput] = useState("West Trade Sub-Branch");
  const [officeParentInput, setOfficeParentInput] = useState<string>(
    initialData.offices[0]?.officeId ?? "HO-001"
  );
  const [officeOpeningDate, setOfficeOpeningDate] = useState(
    initialData.businessDate || "2026-01-16"
  );
  const [officeLimitUsd, setOfficeLimitUsd] = useState("100000.00");

  // Client Onboarding Form
  const [clientPartyId, setClientPartyId] = useState("CUST-001");
  const [clientOfficeId, setClientOfficeId] = useState<string>(
    initialData.offices[0]?.officeId ?? "HO-001"
  );
  const [clientType, setClientType] = useState<"CUSTOMER" | "INVESTOR" | "STAFF">(
    "CUSTOMER"
  );
  const [clientLegalName, setClientLegalName] = useState("Al-Falah Trading LLC");
  const [clientTaxId, setClientTaxId] = useState("TAX-CUST-001");
  const [clientSolvency, setClientSolvency] = useState<
    "SOLVENT" | "INSOLVENT_DISTRESSED"
  >("SOLVENT");
  const [clientOverrideLimitUsd, setClientOverrideLimitUsd] = useState("");
  const [clientActivateImmediately, setClientActivateImmediately] =
    useState(false);

  // Selected Client & KYC Lifecycle Transition
  const clients = useMemo(
    () => data.parties.filter((p) => p.partyType !== "SUPPLIER"),
    [data.parties]
  );
  const suppliers = useMemo(
    () => data.parties.filter((p) => p.partyType === "SUPPLIER"),
    [data.parties]
  );

  const [selectedClientId, setSelectedClientId] = useState<string>(
    clients[0]?.partyId ?? ""
  );
  const [transitionTargetStatus, setTransitionTargetStatus] =
    useState<PartyDto["kycStatus"]>("ACTIVE");
  const [transitionReason, setTransitionReason] = useState(
    "KYC documentation verified"
  );
  const [transitionSolvency, setTransitionSolvency] = useState<
    "SOLVENT" | "INSOLVENT_DISTRESSED"
  >("SOLVENT");
  const [transitionTransferOfficeId, setTransitionTransferOfficeId] =
    useState("");

  // Exposure Monitor State
  const [exposureScopeMode, setExposureScopeMode] = useState<
    "INSTITUTION_WIDE" | "OFFICE_SUBTREE" | "EXACT_OFFICE"
  >("INSTITUTION_WIDE");
  const [exposureScopeOfficeId, setExposureScopeOfficeId] = useState<string>(
    initialData.offices[0]?.officeId ?? "HO-001"
  );
  const [exposureProposedUsd, setExposureProposedUsd] = useState("0.00");
  const [exposureResult, setExposureResult] =
    useState<UnifiedExposureDto | null>(null);
  const [exposureLoading, setExposureLoading] = useState(false);

  // Supplier Onboarding & Verification State
  const [supPartyId, setSupPartyId] = useState("SUP-001");
  const [supOfficeId, setSupOfficeId] = useState<string>(
    initialData.offices[0]?.officeId ?? "HO-001"
  );
  const [supLegalName, setSupLegalName] = useState("Crescent Commodities Supply");
  const [supTaxId, setSupTaxId] = useState("TAX-SUP-001");
  const [supTradeLicense, setSupTradeLicense] = useState("TL-88410");
  const [supBankRef, setSupBankRef] = useState("IBAN-AE0019901");
  const [supCategories, setSupCategories] = useState("ELECTRONICS, AGRICULTURE");
  const [selectedSupplierId, setSelectedSupplierId] = useState<string>(
    suppliers[0]?.partyId ?? ""
  );
  const [verifyNotes, setVerifyNotes] = useState(
    "Trade license and settlement IBAN verified"
  );

  const activeOffices = useMemo(
    () => data.offices.filter((o) => o.status === "ACTIVE"),
    [data.offices]
  );

  const effectiveSelectedClientId = useMemo(() => {
    if (clients.some((c) => c.partyId === selectedClientId)) {
      return selectedClientId;
    }
    return clients[0]?.partyId ?? "";
  }, [clients, selectedClientId]);

  const selectedClient = useMemo(
    () => clients.find((c) => c.partyId === effectiveSelectedClientId) ?? null,
    [clients, effectiveSelectedClientId]
  );

  const effectiveSelectedSupplierId = useMemo(() => {
    if (suppliers.some((s) => s.partyId === selectedSupplierId)) {
      return selectedSupplierId;
    }
    return suppliers[0]?.partyId ?? "";
  }, [suppliers, selectedSupplierId]);

  const selectedSupplier = useMemo(
    () =>
      suppliers.find((s) => s.partyId === effectiveSelectedSupplierId) ?? null,
    [suppliers, effectiveSelectedSupplierId]
  );

  const rootOffice = useMemo(
    () => data.offices.find((o) => o.parentOfficeId === null) ?? null,
    [data.offices]
  );

  const activeClientsCount = useMemo(
    () => clients.filter((c) => c.kycStatus === "ACTIVE").length,
    [clients]
  );

  const verifiedSuppliersCount = useMemo(
    () =>
      suppliers.filter((s) => s.supplierProfile?.verificationStatus === "VERIFIED")
        .length,
    [suppliers]
  );

  async function refreshData(selectClient?: string, selectSupplier?: string) {
    try {
      const res = await getPartiesWorkbenchDataAction();
      if (res.ok) {
        const next = res.data as unknown as PartiesWorkbenchState;
        setData(next);
        if (next.offices.length > 0) {
          const firstActiveId =
            next.offices.find((o) => o.status === "ACTIVE")?.officeId ??
            next.offices[0].officeId;
          if (!next.offices.some((o) => o.officeId === clientOfficeId)) {
            setClientOfficeId(firstActiveId);
          }
          if (!next.offices.some((o) => o.officeId === supOfficeId)) {
            setSupOfficeId(firstActiveId);
          }
          if (!next.offices.some((o) => o.officeId === officeParentInput)) {
            setOfficeParentInput(firstActiveId);
          }
          if (!next.offices.some((o) => o.officeId === exposureScopeOfficeId)) {
            setExposureScopeOfficeId(firstActiveId);
          }
        }
        if (selectClient) {
          setSelectedClientId(selectClient);
        }
        if (selectSupplier) {
          setSelectedSupplierId(selectSupplier);
        }
      } else {
        setFeedback({ tone: "error", code: res.code, message: res.message });
      }
    } catch (err: unknown) {
      setFeedback({
        tone: "error",
        code: "NETWORK_ERROR",
        message:
          err instanceof Error
            ? `Network/server error while refreshing parties workbench: ${err.message}`
            : "Network/server error while refreshing parties workbench.",
      });
    }
  }

  async function loadExposure(
    partyId: string,
    mode: "INSTITUTION_WIDE" | "OFFICE_SUBTREE" | "EXACT_OFFICE",
    officeId: string,
    proposedUsd: string
  ) {
    if (!partyId) {
      setExposureResult(null);
      return;
    }
    setExposureLoading(true);
    try {
      const res = await getUnifiedExposureAction({
        partyId,
        mode,
        officeId: mode === "INSTITUTION_WIDE" ? undefined : officeId,
        proposedAdditionalUsd: proposedUsd,
      });
      if (res.ok) {
        setExposureResult(res.data as unknown as UnifiedExposureDto);
      } else {
        setFeedback({ tone: "error", code: res.code, message: res.message });
      }
    } finally {
      setExposureLoading(false);
    }
  }

  useEffect(() => {
    if (!effectiveSelectedClientId) {
      return;
    }
    let cancelled = false;
    void getUnifiedExposureAction({
      partyId: effectiveSelectedClientId,
      mode: exposureScopeMode,
      officeId:
        exposureScopeMode === "INSTITUTION_WIDE"
          ? undefined
          : exposureScopeOfficeId,
      proposedAdditionalUsd: "0.00",
    }).then((res) => {
      if (cancelled) return;
      if (res.ok) {
        setExposureResult(res.data as unknown as UnifiedExposureDto);
      }
    });
    return () => {
      cancelled = true;
    };
  }, [effectiveSelectedClientId, exposureScopeMode, exposureScopeOfficeId]);

  const displayedExposure =
    effectiveSelectedClientId &&
    exposureResult?.partyId === effectiveSelectedClientId
      ? exposureResult
      : null;

  function handleSeedOffices() {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await seedDefaultOfficesAction();
        if (res.ok) {
          await refreshData();
          setFeedback({
            tone: "success",
            message: `Seeded ${res.data.seededCount} default office(s) (${res.data.existingCount} already existed). Total offices: ${res.data.totalCount}.`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          tone: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleCreateOffice(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await createOfficeAction({
          officeId: officeIdInput,
          name: officeNameInput,
          parentOfficeId: officeParentInput === "__ROOT__" ? null : officeParentInput,
          openingDate: officeOpeningDate,
          singleObligorLimitUsd: officeLimitUsd,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData();
          setFeedback({
            tone: "success",
            message: `Office ${res.data.office?.officeId ?? officeIdInput} created at hierarchy ${res.data.office?.hierarchy ?? ""} (cmd ${res.data.commandId}).`,
          });
          setOfficeIdInput("");
          setOfficeNameInput("");
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          tone: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleCreateClient(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await createPartyAction({
          partyId: clientPartyId.trim() || undefined,
          officeId: clientOfficeId,
          partyType: clientType,
          legalName: clientLegalName,
          taxOrIdRef: clientTaxId,
          solvencyStatus: clientSolvency,
          singleObligorOverrideLimitUsd: clientOverrideLimitUsd,
          activateImmediately: clientActivateImmediately,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          const createdId = res.data.party?.partyId;
          await refreshData(createdId);
          if (createdId) {
            await loadExposure(
              createdId,
              exposureScopeMode,
              exposureScopeOfficeId,
              exposureProposedUsd
            );
          }
          setFeedback({
            tone: "success",
            message: `Client ${createdId ?? ""} onboarded with status ${res.data.party?.kycStatus ?? "PENDING"} (cmd ${res.data.commandId}).`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          tone: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleTransitionClient(
    party: PartyDto,
    targetStatus: PartyDto["kycStatus"],
    reasonOverride?: string
  ) {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    const reasonText = reasonOverride ?? transitionReason;
    startTransition(async () => {
      try {
        const res = await transitionPartyStatusAction({
          partyId: party.partyId,
          targetStatus,
          reason: reasonText,
          solvencyStatus: transitionSolvency,
          transferToOfficeId: transitionTransferOfficeId || undefined,
          expectedVersion: party.version,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(party.partyId);
          await loadExposure(
            party.partyId,
            exposureScopeMode,
            exposureScopeOfficeId,
            exposureProposedUsd
          );
          setFeedback({
            tone: "success",
            message: `Party ${party.partyId} transitioned ${party.kycStatus} → ${res.data.party?.kycStatus ?? targetStatus} (v${res.data.party?.version ?? party.version + 1}).`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          tone: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleCreateSupplier(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await createSupplierAction({
          partyId: supPartyId.trim() || undefined,
          officeId: supOfficeId,
          legalName: supLegalName,
          taxOrIdRef: supTaxId,
          tradeLicenseRef: supTradeLicense,
          settlementBankRef: supBankRef,
          allowedCommodityCategories: supCategories,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          const createdId = res.data.party?.partyId;
          await refreshData(undefined, createdId);
          setFeedback({
            tone: "success",
            message: `Supplier ${createdId ?? ""} onboarded as UNVERIFIED (created by ${data.actorId}). Switch actor for 4-eyes verification.`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          tone: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleVerifySupplier(
    supplier: PartyDto,
    targetStatus: SupplierProfileDto["verificationStatus"]
  ) {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await verifySupplierAction({
          partyId: supplier.partyId,
          targetVerificationStatus: targetStatus,
          verificationNotes: verifyNotes,
          expectedVersion: supplier.version,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(undefined, supplier.partyId);
          setFeedback({
            tone: "success",
            message: `Supplier ${supplier.partyId} updated to ${res.data.party?.supplierProfile?.verificationStatus ?? targetStatus} (KYC: ${res.data.party?.kycStatus ?? ""}) by ${data.actorId}.`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          tone: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  return (
    <motion.div
      initial={{ opacity: 0, y: 6 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.22 }}
      className="min-h-full bg-[#f8f9fa] text-[#0f172a]"
    >
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          { label: "Parties & Offices" },
          {
            label:
              activeTab === "overview"
                ? "Overview"
                : activeTab === "offices"
                  ? "Malang Offices"
                  : activeTab === "clients"
                    ? "Clients (KYC)"
                    : "Suppliers",
          },
        ]}
        rightSlot={
          data.offices.length === 0 ? (
            <button
              id="btn-seed-offices"
              type="button"
              disabled={isPending}
              onClick={handleSeedOffices}
              className="inline-flex h-[34px] items-center gap-1.5 rounded-lg bg-[#0f4c3a] px-3.5 text-xs font-semibold text-white transition hover:bg-[#0a3629] disabled:opacity-50"
            >
              <Sparkles className="h-3.5 w-3.5" />
              <span>Seed Offices</span>
            </button>
          ) : undefined
        }
      />

      <div className="mx-auto max-w-7xl space-y-5 p-4 md:p-6">
        {/* Feedback Banner */}
        {feedback && (
          <div
            role="alert"
            data-testid="parties-feedback"
            className={`flex items-start gap-2.5 rounded-lg border px-4 py-3 text-sm ${
              feedback.tone === "success"
                ? "border-[#0f4c3a]/25 bg-[#e6f0ec] text-[#0f4c3a]"
                : "border-rose-200 bg-rose-50 text-rose-900"
            }`}
          >
            {feedback.tone === "success" ? (
              <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[#0f4c3a]" />
            ) : (
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-rose-700" />
            )}
            <div className="min-w-0 flex-1 break-words">
              {feedback.code && (
                <span className="mr-2 font-mono text-xs font-bold uppercase">
                  [{feedback.code}]
                </span>
              )}
              <span>{feedback.message}</span>
            </div>
          </div>
        )}

        {/* Underline Navigation Tabs (mobile/tablet only; desktop uses Odoo 19 top bar) */}
        <div className="border-b border-[#dee2e6] lg:hidden">
          <div role="tablist" className="flex w-full flex-wrap gap-1">
            <button
              id="tab-parties-overview"
              role="tab"
              type="button"
              aria-selected={activeTab === "overview"}
              onClick={() => setActiveTab("overview")}
              className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "overview"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              <LayoutDashboard className="h-3.5 w-3.5" />
              <span>Overview</span>
            </button>

            <button
              id="tab-offices"
              role="tab"
              type="button"
              aria-selected={activeTab === "offices"}
              onClick={() => setActiveTab("offices")}
              className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "offices"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              <Building2 className="h-3.5 w-3.5" />
              <span>Office Hierarchy ({data.offices.length})</span>
            </button>

            <button
              id="tab-clients"
              role="tab"
              type="button"
              aria-selected={activeTab === "clients"}
              onClick={() => setActiveTab("clients")}
              className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "clients"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              <UserCheck className="h-3.5 w-3.5" />
              <span>Clients &amp; Exposure ({clients.length})</span>
            </button>

            <button
              id="tab-suppliers"
              role="tab"
              type="button"
              aria-selected={activeTab === "suppliers"}
              onClick={() => setActiveTab("suppliers")}
              className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "suppliers"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              <Truck className="h-3.5 w-3.5" />
              <span>Verified Suppliers ({suppliers.length})</span>
            </button>
          </div>
        </div>

        {/* OVERVIEW LANDING TAB */}
        {activeTab === "overview" && (
          <div className="space-y-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="flex items-center justify-between text-xs font-medium text-[#495057]">
                  <span>Active Offices</span>
                  <GitBranch className="h-4 w-4 text-[#0f4c3a]" />
                </div>
                <div className="mizan-tabular mt-2 font-mono text-2xl font-bold text-[#0f172a]">
                  {activeOffices.length}
                </div>
                <div className="mt-1 text-xs text-[#5b646c]">
                  Root: {rootOffice ? `${rootOffice.officeId} (${rootOffice.hierarchy})` : "Unseeded"}
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="flex items-center justify-between text-xs font-medium text-[#495057]">
                  <span>Active Clients</span>
                  <Users className="h-4 w-4 text-[#0f4c3a]" />
                </div>
                <div className="mizan-tabular mt-2 font-mono text-2xl font-bold text-[#0f172a]">
                  {activeClientsCount}
                  <span className="ml-1 text-sm font-normal text-[#5b646c]">/ {clients.length}</span>
                </div>
                <div className="mt-1 text-xs text-[#5b646c]">KYC-approved obligors &amp; investors</div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="flex items-center justify-between text-xs font-medium text-[#495057]">
                  <span>Verified Suppliers</span>
                  <Truck className="h-4 w-4 text-[#0f4c3a]" />
                </div>
                <div className="mizan-tabular mt-2 font-mono text-2xl font-bold text-[#0f172a]">
                  {verifiedSuppliersCount}
                  <span className="ml-1 text-sm font-normal text-[#5b646c]">/ {suppliers.length}</span>
                </div>
                <div className="mt-1 text-xs text-[#5b646c]">Procurement-eligible (4-eyes checked)</div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="flex items-center justify-between text-xs font-medium text-[#495057]">
                  <span>Head Office Limit</span>
                  <Scale className="h-4 w-4 text-[#0f4c3a]" />
                </div>
                <div className="mt-2 flex flex-wrap items-center gap-1.5">
                  <span className="mizan-tabular font-mono text-xl font-bold text-[#0f172a]">
                    {rootOffice
                      ? formatMinor(BigInt(rootOffice.singleObligorLimitMinor), "USD")
                      : "$500,000.00"}
                  </span>
                  <AssetUnitBadge assetCode="USD" />
                </div>
                <div className="mt-1 text-xs text-[#5b646c]">Single Obligor Limit (BMPD)</div>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
                <div className="border-b border-[#e9ecef] pb-3">
                  <h2 className="text-sm font-bold text-[#0f172a]">KYC &amp; Supplier Readiness</h2>
                  <p className="text-xs text-[#5b646c]">Directory coverage across Malang offices, clients, and vendors</p>
                </div>
                <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3">
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[11px] text-[#5b646c]">Office Coverage</div>
                    <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                      {activeOffices.length} / {data.offices.length}
                    </div>
                  </div>
                  <div className="rounded-md border border-[#b2dfdb] bg-[#e6f4f1] p-3">
                    <div className="text-[11px] text-[#0a5c56]">KYC Pending</div>
                    <div className="mt-0.5 font-mono text-lg font-bold text-[#0f4c3a] mizan-tabular">
                      {clients.length - activeClientsCount}
                    </div>
                  </div>
                  <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                    <div className="text-[11px] text-[#5b646c]">Unverified Vendors</div>
                    <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                      {suppliers.length - verifiedSuppliersCount}
                    </div>
                  </div>
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
                <div className="border-b border-[#e9ecef] pb-3">
                  <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                  <p className="text-xs text-[#5b646c]">Manage branch hierarchy, KYC onboarding, or vendors</p>
                </div>
                <div className="mt-3 space-y-2">
                  {[
                    {
                      tab: "offices" as ActiveTab,
                      title: "Malang Offices Hierarchy",
                      desc: `${data.offices.length} office node(s) & BMPD authority`,
                      icon: Building2,
                    },
                    {
                      tab: "clients" as ActiveTab,
                      title: "Clients & Unified Exposure",
                      desc: `${clients.length} CIF/KYC profile(s) & obligor check`,
                      icon: UserCheck,
                    },
                    {
                      tab: "suppliers" as ActiveTab,
                      title: "Verified Suppliers",
                      desc: `${suppliers.length} vendor(s) for Murabaha procurement`,
                      icon: Truck,
                    },
                  ].map((action) => {
                    const Icon = action.icon;
                    return (
                      <button
                        key={action.tab}
                        type="button"
                        onClick={() => setActiveTab(action.tab)}
                        className="group flex w-full items-center justify-between gap-3 rounded-lg border border-[#dee2e6] bg-[#f8f9fa] px-3.5 py-2.5 text-left transition-colors hover:border-[#0f4c3a]/40 hover:bg-[#e6f4f1]/60"
                      >
                        <div className="flex min-w-0 items-center gap-3">
                          <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md border border-[#dee2e6] bg-white text-[#0f4c3a]">
                            <Icon className="h-4 w-4" aria-hidden="true" />
                          </span>
                          <div className="min-w-0">
                            <div className="truncate text-xs font-bold text-[#0f172a]">{action.title}</div>
                            <div className="truncate text-[11px] text-[#5b646c]">{action.desc}</div>
                          </div>
                        </div>
                        <ArrowRight className="h-3.5 w-3.5 shrink-0 text-[#868e96] group-hover:text-[#0f4c3a]" />
                      </button>
                    );
                  })}
                </div>
              </div>
            </div>

            <BssMalangOfficesBanner />
          </div>
        )}

        {/* TAB 1: OFFICE HIERARCHY TREE */}
        {activeTab === "offices" && (
          <div className="space-y-4">
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
            <div className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white lg:col-span-2">
              <div className="flex items-center justify-between border-b border-[#dee2e6] bg-[#f8f9fa] px-5 py-3">
                <div>
                  <h2 className="text-sm font-semibold text-[#0f172a]">
                    Malang Branch Network &amp; Hierarchy
                  </h2>
                  <p className="text-xs text-[#334155]">
                    Parent-child branch tree and Single Obligor Limit (BMPD) structure.
                  </p>
                </div>
              </div>

              {data.offices.length === 0 ? (
                <div className="p-8 text-center">
                  <p className="text-sm font-medium text-[#0f172a]">
                    No offices seeded in epoch{" "}
                    <span className="font-mono">{data.epochId}</span>.
                  </p>
                  <p className="mt-1 text-xs text-[#334155]">
                    Click &ldquo;Seed Offices&rdquo; above to bootstrap the
                    Malang branch hierarchy.
                  </p>
                </div>
              ) : (
                <div className="divide-y divide-[#dee2e6]">
                  {data.offices.map((office) => {
                    const indentPx = Math.min(office.depth * 24, 96);
                    const descendantsCount = data.offices.filter(
                      (o) =>
                        o.officeId !== office.officeId &&
                        o.hierarchy.startsWith(office.hierarchy)
                    ).length;

                    return (
                      <div
                        key={office.officeId}
                        data-testid={`office-row-${office.officeId}`}
                        className="flex flex-col gap-2 px-5 py-3 transition-colors hover:bg-[#f1f5f9] sm:flex-row sm:items-center sm:justify-between"
                      >
                        <div
                          className="flex items-start gap-2.5"
                          style={{ paddingLeft: `${indentPx}px` }}
                        >
                          <div className="mizan-tabular mt-0.5 flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-[#dee2e6] bg-[#f8f9fa] font-mono text-xs font-bold text-[#334155]">
                            {office.numericId}
                          </div>
                          <div className="min-w-0">
                            <div className="flex flex-wrap items-center gap-2">
                              <span className="font-mono text-sm font-bold text-[#0f172a]">
                                {office.officeId}
                              </span>
                              <span className="text-sm font-medium text-[#334155]">
                                {office.name}
                              </span>
                              <span className="rounded border border-[#0f4c3a]/25 bg-[#e6f0ec] px-1.5 py-0.5 font-mono text-[11px] font-semibold text-[#0f4c3a]">
                                {office.hierarchy}
                              </span>
                              {office.parentOfficeId === null && (
                                <span className="rounded border border-[#dee2e6] bg-[#f8f9fa] px-1.5 py-0.5 text-[10px] font-bold uppercase text-[#334155]">
                                  ROOT
                                </span>
                              )}
                            </div>
                            <div className="mt-1 flex flex-wrap items-center gap-3 text-xs text-[#64748b]">
                              <span>Depth {office.depth}</span>
                              <span>Opened {office.openingDate}</span>
                              {office.parentOfficeId && (
                                <span>
                                  Parent:{" "}
                                  <span className="font-mono">
                                    {office.parentOfficeId}
                                  </span>
                                </span>
                              )}
                              <span>{descendantsCount} child branch(es)</span>
                            </div>
                          </div>
                        </div>

                        <div className="flex items-center justify-between gap-4 sm:justify-end">
                          <div className="text-right">
                            <div className="text-[11px] uppercase tracking-wide text-[#64748b]">
                              Obligor Cap
                            </div>
                            <div className="mizan-tabular flex items-center justify-end gap-1.5 font-mono text-xs font-semibold text-[#0f172a]">
                              <span>
                                {formatUsdPlain(office.singleObligorLimitMinor)}
                              </span>
                              <AssetUnitBadge assetCode="USD" />
                            </div>
                          </div>
                          <StatusBadge status={office.status} />
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>

            {/* Create Office Form */}
            <form
              onSubmit={handleCreateOffice}
              className="o_form_sheet h-fit space-y-3.5"
            >
              <div className="flex items-center gap-2 border-b border-[#dee2e6] pb-3">
                <Plus className="h-4 w-4 text-[#0f4c3a]" />
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Create Branch Office
                </h2>
              </div>

              <div className="space-y-1">
                <label
                  htmlFor="input-office-id"
                  className="text-xs font-medium text-[#334155]"
                >
                  Office Code
                </label>
                <input
                  id="input-office-id"
                  type="text"
                  required
                  value={officeIdInput}
                  onChange={(e) => setOfficeIdInput(e.target.value)}
                  placeholder="e.g. BR-003 or SUB_05"
                  className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                />
              </div>

              <div className="space-y-1">
                <label
                  htmlFor="input-office-name"
                  className="text-xs font-medium text-[#334155]"
                >
                  Branch Name
                </label>
                <input
                  id="input-office-name"
                  type="text"
                  required
                  value={officeNameInput}
                  onChange={(e) => setOfficeNameInput(e.target.value)}
                  placeholder="Branch display name"
                  className="w-full rounded-md border border-[#ced4da] px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                />
              </div>

              <div className="space-y-1">
                <label
                  htmlFor="input-office-parent"
                  className="text-xs font-medium text-[#334155]"
                >
                  Parent Office
                </label>
                <select
                  id="input-office-parent"
                  value={officeParentInput}
                  onChange={(e) => setOfficeParentInput(e.target.value)}
                  className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                >
                  {activeOffices.length === 0 && (
                    <option value="__ROOT__">(Root Head Office)</option>
                  )}
                  {activeOffices.map((o) => (
                    <option key={o.officeId} value={o.officeId}>
                      {o.officeId} — {o.name} ({o.hierarchy})
                    </option>
                  ))}
                </select>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1">
                  <label
                    htmlFor="input-office-date"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Opening Date
                  </label>
                  <input
                    id="input-office-date"
                    type="date"
                    required
                    value={officeOpeningDate}
                    onChange={(e) => setOfficeOpeningDate(e.target.value)}
                    className="w-full rounded-md border border-[#ced4da] px-2.5 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>

                <div className="space-y-1">
                  <label
                    htmlFor="input-office-limit"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Obligor Cap (USD)
                  </label>
                  <input
                    id="input-office-limit"
                    type="text"
                    required
                    value={officeLimitUsd}
                    onChange={(e) => setOfficeLimitUsd(e.target.value)}
                    placeholder="150000.00"
                    className="mizan-tabular w-full rounded-md border border-[#ced4da] px-2.5 py-2 text-right font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
              </div>

              <button
                id="btn-create-office"
                type="submit"
                disabled={isPending}
                className="w-full rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-medium text-white transition hover:bg-[#0a3629] disabled:opacity-50"
              >
                Create Branch Office
              </button>
            </form>
          </div>
          </div>
        )}

      {/* TAB 2: CLIENT KYC & UNIFIED EXPOSURE MONITOR */}
      {activeTab === "clients" && (
        <div className="space-y-5">
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
            {/* Onboard Client Form */}
            <form
              onSubmit={handleCreateClient}
              className="o_form_sheet space-y-3.5"
            >
              <div className="flex items-center justify-between border-b border-[#dee2e6] pb-3">
                <div className="flex items-center gap-2">
                  <Plus className="h-4 w-4 text-[#0f4c3a]" />
                  <h2 className="text-sm font-semibold text-[#0f172a]">
                    Onboard Client Party
                  </h2>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1">
                  <label
                    htmlFor="input-client-id"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Party ID (optional)
                  </label>
                  <input
                    id="input-client-id"
                    type="text"
                    value={clientPartyId}
                    onChange={(e) => setClientPartyId(e.target.value)}
                    placeholder="CUST-001"
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-client-office"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Owning Branch
                  </label>
                  <select
                    id="input-client-office"
                    value={clientOfficeId}
                    onChange={(e) => setClientOfficeId(e.target.value)}
                    className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    {activeOffices.map((o) => (
                      <option key={o.officeId} value={o.officeId}>
                        {o.officeId} — {o.name}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1">
                  <label
                    htmlFor="input-client-name"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Legal Name
                  </label>
                  <input
                    id="input-client-name"
                    type="text"
                    required
                    value={clientLegalName}
                    onChange={(e) => setClientLegalName(e.target.value)}
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-client-tax"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Tax / National ID
                  </label>
                  <input
                    id="input-client-tax"
                    type="text"
                    required
                    value={clientTaxId}
                    onChange={(e) => setClientTaxId(e.target.value)}
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <div className="space-y-1">
                  <label
                    htmlFor="input-client-type"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Party Type
                  </label>
                  <select
                    id="input-client-type"
                    value={clientType}
                    onChange={(e) =>
                      setClientType(
                        e.target.value as "CUSTOMER" | "INVESTOR" | "STAFF"
                      )
                    }
                    className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="CUSTOMER">CUSTOMER</option>
                    <option value="INVESTOR">INVESTOR</option>
                    <option value="STAFF">STAFF</option>
                  </select>
                </div>

                <div className="space-y-1">
                  <label
                    htmlFor="input-client-solvency"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Solvency
                  </label>
                  <select
                    id="input-client-solvency"
                    value={clientSolvency}
                    onChange={(e) =>
                      setClientSolvency(
                        e.target.value as "SOLVENT" | "INSOLVENT_DISTRESSED"
                      )
                    }
                    className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="SOLVENT">SOLVENT</option>
                    <option value="INSOLVENT_DISTRESSED">
                      INSOLVENT_DISTRESSED
                    </option>
                  </select>
                </div>

                <div className="space-y-1">
                  <label
                    htmlFor="input-client-limit"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Limit Override (USD)
                  </label>
                  <input
                    id="input-client-limit"
                    type="text"
                    value={clientOverrideLimitUsd}
                    onChange={(e) => setClientOverrideLimitUsd(e.target.value)}
                    placeholder="Branch default"
                    className="mizan-tabular w-full rounded-md border border-[#ced4da] px-2.5 py-2 text-right font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
              </div>

              <label className="flex items-center gap-2 text-xs text-[#334155]">
                <input
                  type="checkbox"
                  checked={clientActivateImmediately}
                  onChange={(e) => setClientActivateImmediately(e.target.checked)}
                  className="rounded border-[#ced4da] text-[#0f4c3a] focus:ring-[#0f4c3a]"
                />
                <span>Activate immediately (otherwise starts PENDING)</span>
              </label>

              <button
                id="btn-create-client"
                type="submit"
                disabled={isPending || activeOffices.length === 0}
                className="w-full rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-medium text-white transition hover:bg-[#0a3629] disabled:opacity-50"
              >
                Onboard Client
              </button>
            </form>

            {/* Unified Client Exposure Monitor */}
            <div
              data-testid="unified-exposure-panel"
              className="o_form_sheet flex flex-col justify-between space-y-4"
            >
              <div>
                <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#dee2e6] pb-3">
                  <div className="flex items-center gap-2">
                    <Scale className="h-4 w-4 text-[#0f4c3a]" />
                    <h2 className="text-sm font-semibold text-[#0f172a]">
                      Unified Client Exposure Monitor
                    </h2>
                  </div>
                  {displayedExposure && (
                    <StatusBadge
                      status={
                        displayedExposure.isLimitExceeded ? "FAILED" : "ACTIVE"
                      }
                      tone={
                        displayedExposure.isLimitExceeded ? "danger" : "success"
                      }
                      label={
                        displayedExposure.isLimitExceeded
                          ? "LIMIT EXCEEDED"
                          : "WITHIN LIMIT"
                      }
                    />
                  )}
                </div>

                <div className="mt-3 grid grid-cols-1 gap-2.5 sm:grid-cols-3">
                  <div className="space-y-1">
                    <label
                      htmlFor="exposure-party-select"
                      className="text-[11px] font-medium text-[#334155]"
                    >
                      Client
                    </label>
                    <select
                      id="exposure-party-select"
                      value={effectiveSelectedClientId}
                      onChange={(e) => setSelectedClientId(e.target.value)}
                      className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-1.5 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    >
                      {clients.length === 0 && (
                        <option value="">No clients</option>
                      )}
                      {clients.map((c) => (
                        <option key={c.partyId} value={c.partyId}>
                          {c.partyId} ({c.kycStatus})
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="space-y-1">
                    <label
                      htmlFor="exposure-scope-select"
                      className="text-[11px] font-medium text-[#334155]"
                    >
                      Office Scope
                    </label>
                    <select
                      id="exposure-scope-select"
                      value={exposureScopeMode}
                      onChange={(e) =>
                        setExposureScopeMode(
                          e.target.value as
                            | "INSTITUTION_WIDE"
                            | "OFFICE_SUBTREE"
                            | "EXACT_OFFICE"
                        )
                      }
                      className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-1.5 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    >
                      <option value="INSTITUTION_WIDE">INSTITUTION_WIDE</option>
                      <option value="OFFICE_SUBTREE">OFFICE_SUBTREE</option>
                      <option value="EXACT_OFFICE">EXACT_OFFICE</option>
                    </select>
                  </div>

                  <div className="space-y-1">
                    <label
                      htmlFor="exposure-proposed-input"
                      className="text-[11px] font-medium text-[#334155]"
                    >
                      Proposed Add (USD)
                    </label>
                    <div className="flex gap-1.5">
                      <input
                        id="exposure-proposed-input"
                        type="text"
                        value={exposureProposedUsd}
                        onChange={(e) => setExposureProposedUsd(e.target.value)}
                        className="mizan-tabular w-full min-w-0 rounded-md border border-[#ced4da] px-2.5 py-1.5 text-right font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                      />
                      <button
                        type="button"
                        disabled={!effectiveSelectedClientId || exposureLoading}
                        onClick={() =>
                          void loadExposure(
                            effectiveSelectedClientId,
                            exposureScopeMode,
                            exposureScopeOfficeId,
                            exposureProposedUsd
                          )
                        }
                        className="shrink-0 rounded-md border border-[#ced4da] bg-[#f8f9fa] px-2.5 py-1.5 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9] disabled:opacity-50"
                      >
                        Calc
                      </button>
                    </div>
                  </div>
                </div>

                {exposureScopeMode !== "INSTITUTION_WIDE" && (
                  <div className="mt-2.5">
                    <select
                      value={exposureScopeOfficeId}
                      onChange={(e) => setExposureScopeOfficeId(e.target.value)}
                      className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-1.5 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                    >
                      {data.offices.map((o) => (
                        <option key={o.officeId} value={o.officeId}>
                          Scope: {o.officeId} ({o.hierarchy})
                        </option>
                      ))}
                    </select>
                  </div>
                )}

                {!displayedExposure ? (
                  <div className="mt-4 rounded-lg border border-dashed border-[#ced4da] p-6 text-center text-xs text-[#334155]">
                    {exposureLoading
                      ? "Computing exact BigInt exposure..."
                      : "Create or select a client to inspect real-time unified obligor exposure."}
                  </div>
                ) : (
                  <div className="mt-4 space-y-3">
                    <div className="grid grid-cols-2 gap-2.5">
                      <div className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] p-2.5">
                        <div className="text-[11px] text-[#64748b]">
                          Murabaha Principal (1210/1230)
                        </div>
                        <div
                          data-testid="exp-murabaha-principal"
                          className="mizan-tabular mt-0.5 font-mono text-sm font-bold text-[#0f172a]"
                        >
                          {formatUsdPlain(displayedExposure.murabahaPrincipalMinor)}
                        </div>
                      </div>
                      <div className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] p-2.5">
                        <div className="text-[11px] text-[#64748b]">
                          Deferred Margin (1215)
                        </div>
                        <div
                          data-testid="exp-murabaha-margin"
                          className="mizan-tabular mt-0.5 font-mono text-sm font-bold text-[#0f172a]"
                        >
                          {formatUsdPlain(
                            displayedExposure.murabahaDeferredMarginMinor
                          )}
                        </div>
                      </div>
                      <div className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] p-2.5">
                        <div className="text-[11px] text-[#64748b]">
                          Ta&apos;widh Receivable (1240)
                        </div>
                        <div
                          data-testid="exp-tawidh"
                          className="mizan-tabular mt-0.5 font-mono text-sm font-bold text-[#0f172a]"
                        >
                          {formatUsdPlain(displayedExposure.tawidhReceivableMinor)}
                        </div>
                      </div>
                      <div className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] p-2.5">
                        <div className="text-[11px] text-[#64748b]">
                          Salam Advance (1220)
                        </div>
                        <div
                          data-testid="exp-salam"
                          className="mizan-tabular mt-0.5 font-mono text-sm font-bold text-[#0f172a]"
                        >
                          {formatUsdPlain(displayedExposure.salamAdvanceMinor)}
                        </div>
                      </div>
                    </div>

                    <div className="rounded-lg border border-[#0f4c3a]/25 bg-[#e6f0ec]/50 p-3">
                      <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
                        <div>
                          <div className="text-[11px] font-medium text-[#334155]">
                            Total Active Exposure
                          </div>
                          <div
                            data-testid="exp-total-active"
                            className="mizan-tabular font-mono text-sm font-bold text-[#0f172a]"
                          >
                            {formatUsdPlain(
                              displayedExposure.totalActiveExposureMinor
                            )}
                          </div>
                        </div>
                        <div>
                          <div className="text-[11px] font-medium text-[#334155]">
                            Effective Obligor Limit
                          </div>
                          <div
                            data-testid="exp-effective-limit"
                            className="mizan-tabular font-mono text-sm font-bold text-[#0f172a]"
                          >
                            {formatUsdPlain(displayedExposure.effectiveLimitMinor)}
                          </div>
                        </div>
                        <div>
                          <div className="text-[11px] font-medium text-[#334155]">
                            Remaining Headroom
                          </div>
                          <div
                            data-testid="exp-headroom"
                            className={`mizan-tabular font-mono text-sm font-bold ${
                              displayedExposure.isLimitExceeded
                                ? "text-rose-700"
                                : "text-[#0f4c3a]"
                            }`}
                          >
                            {formatUsdPlain(
                              displayedExposure.remainingHeadroomMinor
                            )}
                          </div>
                        </div>
                      </div>
                      <div className="mizan-tabular mt-2 flex flex-wrap gap-3 border-t border-[#0f4c3a]/20 pt-2 font-mono text-[11px] text-[#334155]">
                        <span>
                          Active Murabaha: {displayedExposure.activeMurabahaCount}
                        </span>
                        <span>
                          Active Salam: {displayedExposure.activeSalamCount}
                        </span>
                        <span>
                          Active Deposits: {displayedExposure.activeDepositCount}
                        </span>
                      </div>
                    </div>
                  </div>
                )}
              </div>
            </div>
          </div>

          {/* Client KYC Lifecycle Controls & Directory */}
          <div className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white">
            <div className="flex flex-col gap-3 border-b border-[#dee2e6] bg-[#f8f9fa] px-5 py-3.5 sm:flex-row sm:items-center sm:justify-between">
              <div>
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Client Directory &amp; KYC State Machine
                </h2>
                <p className="text-xs text-[#334155]">
                  Select a client to execute KYC transitions (PENDING → ACTIVE →
                  ON_HOLD → CLOSED / BLACKLISTED) or inspect status history.
                </p>
              </div>
            </div>

            {selectedClient && (
              <div className="border-b border-[#dee2e6] bg-[#f8f9fa]/70 px-5 py-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="font-mono text-sm font-bold text-[#0f172a]">
                      {selectedClient.partyId}
                    </span>
                    <span className="text-sm font-medium text-[#334155]">
                      {selectedClient.legalName}
                    </span>
                    <span data-testid="selected-client-kyc-status">
                      <StatusBadge status={selectedClient.kycStatus} />
                    </span>
                    <span className="mizan-tabular font-mono text-xs text-[#64748b]">
                      v{selectedClient.version} · {selectedClient.officeId} (
                      {selectedClient.officeHierarchy})
                    </span>
                  </div>
                </div>

                <div className="mt-3 grid grid-cols-1 gap-2.5 md:grid-cols-5">
                  <select
                    id="transition-target-status"
                    value={transitionTargetStatus}
                    onChange={(e) =>
                      setTransitionTargetStatus(
                        e.target.value as PartyDto["kycStatus"]
                      )
                    }
                    className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="ACTIVE">Target: ACTIVE</option>
                    <option value="ON_HOLD">Target: ON_HOLD</option>
                    <option value="CLOSED">Target: CLOSED</option>
                    <option value="BLACKLISTED">Target: BLACKLISTED</option>
                  </select>

                  <input
                    id="transition-reason"
                    type="text"
                    value={transitionReason}
                    onChange={(e) => setTransitionReason(e.target.value)}
                    placeholder="Audit reason (min 3 chars)"
                    className="w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none md:col-span-2"
                  />

                  <select
                    value={transitionTransferOfficeId}
                    onChange={(e) =>
                      setTransitionTransferOfficeId(e.target.value)
                    }
                    className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="">Keep Branch ({selectedClient.officeId})</option>
                    {activeOffices
                      .filter((o) => o.officeId !== selectedClient.officeId)
                      .map((o) => (
                        <option key={o.officeId} value={o.officeId}>
                          Transfer → {o.officeId}
                        </option>
                      ))}
                  </select>

                  <button
                    id="btn-apply-kyc-transition"
                    type="button"
                    disabled={isPending}
                    onClick={() =>
                      handleTransitionClient(
                        selectedClient,
                        transitionTargetStatus
                      )
                    }
                    className="rounded-md bg-[#0f4c3a] px-3.5 py-2 text-xs font-medium text-white transition hover:bg-[#0a3629] disabled:opacity-50"
                  >
                    Apply Transition
                  </button>
                </div>

                {/* Quick Transition Shortcuts & Solvency */}
                <div className="mt-2.5 flex flex-wrap items-center gap-2">
                  <span className="text-[11px] font-medium text-[#334155]">
                    Quick actions:
                  </span>
                  <button
                    id="btn-quick-activate"
                    type="button"
                    disabled={isPending}
                    onClick={() =>
                      handleTransitionClient(
                        selectedClient,
                        "ACTIVE",
                        "KYC approved and activated"
                      )
                    }
                    className="rounded border border-[#0f4c3a]/30 bg-white px-2.5 py-1 text-[11px] font-semibold text-[#0f4c3a] hover:bg-[#e6f0ec] disabled:opacity-50"
                  >
                    Set ACTIVE
                  </button>
                  <button
                    id="btn-quick-hold"
                    type="button"
                    disabled={isPending}
                    onClick={() =>
                      handleTransitionClient(
                        selectedClient,
                        "ON_HOLD",
                        "Compliance KYC refresh hold"
                      )
                    }
                    className="rounded border border-orange-200 bg-white px-2.5 py-1 text-[11px] font-semibold text-orange-800 hover:bg-orange-50 disabled:opacity-50"
                  >
                    Place ON_HOLD
                  </button>
                  <button
                    id="btn-quick-close"
                    type="button"
                    disabled={isPending}
                    onClick={() =>
                      handleTransitionClient(
                        selectedClient,
                        "CLOSED",
                        "Client account closed with zero exposure"
                      )
                    }
                    className="rounded border border-[#ced4da] bg-white px-2.5 py-1 text-[11px] font-semibold text-[#334155] hover:bg-[#f1f5f9] disabled:opacity-50"
                  >
                    Close Account
                  </button>
                  <button
                    id="btn-quick-blacklist"
                    type="button"
                    disabled={isPending}
                    onClick={() =>
                      handleTransitionClient(
                        selectedClient,
                        "BLACKLISTED",
                        "Sanctions / compliance permanent block"
                      )
                    }
                    className="rounded border border-rose-200 bg-white px-2.5 py-1 text-[11px] font-semibold text-rose-800 hover:bg-rose-50 disabled:opacity-50"
                  >
                    Blacklist (Terminal)
                  </button>
                  <div className="ml-auto flex items-center gap-1.5">
                    <span className="text-[11px] text-[#64748b]">Solvency:</span>
                    <select
                      value={transitionSolvency}
                      onChange={(e) =>
                        setTransitionSolvency(
                          e.target.value as "SOLVENT" | "INSOLVENT_DISTRESSED"
                        )
                      }
                      className="rounded border border-[#ced4da] bg-white px-2 py-1 text-[11px] text-[#0f172a]"
                    >
                      <option value="SOLVENT">SOLVENT</option>
                      <option value="INSOLVENT_DISTRESSED">
                        INSOLVENT_DISTRESSED
                      </option>
                    </select>
                  </div>
                </div>

                {/* Status History Trail */}
                {selectedClient.statusHistory.length > 0 && (
                  <div className="mt-3 border-t border-[#dee2e6] pt-2.5">
                    <div className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wide text-[#334155]">
                      <History className="h-3.5 w-3.5" />
                      <span>
                        Immutable Status History ({selectedClient.statusHistory.length})
                      </span>
                    </div>
                    <div className="mt-1.5 space-y-1">
                      {selectedClient.statusHistory.map((h, idx) => (
                        <div
                          key={`${h.changedAtUtc}-${idx}`}
                          className="flex flex-wrap items-center gap-2 font-mono text-[11px] text-[#334155]"
                        >
                          <span className="font-semibold text-[#0f172a]">
                            {h.fromStatus ?? "(NEW)"} → {h.toStatus}
                          </span>
                          <span className="font-sans text-[#334155]">
                            {h.reason}
                          </span>
                          <span className="text-[#64748b]">
                            by {h.changedByUserId}
                          </span>
                        </div>
                      ))}
                    </div>
                  </div>
                )}
              </div>
            )}

            <div className="max-h-[540px] overflow-auto">
              <table className="w-full text-left text-xs">
                <thead className="sticky top-0 z-10 border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-4 py-0">Party ID</th>
                    <th className="px-4 py-0">Legal Name</th>
                    <th className="px-4 py-0">Type</th>
                    <th className="px-4 py-0">Branch</th>
                    <th className="px-4 py-0">Solvency</th>
                    <th className="px-4 py-0">KYC Status</th>
                    <th className="px-4 py-0 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {clients.length === 0 ? (
                    <tr>
                      <td
                        colSpan={7}
                        className="px-4 py-8 text-center text-[#64748b]"
                      >
                        No clients onboarded yet. Use the Onboard Client Party
                        form above to register a new client.
                      </td>
                    </tr>
                  ) : (
                    clients.map((c) => {
                      const isSelected = c.partyId === effectiveSelectedClientId;
                      return (
                        <tr
                          key={c.partyId}
                          data-testid={`client-row-${c.partyId}`}
                          className={`h-[40px] transition-colors ${
                            isSelected
                              ? "border-l-4 border-l-[#0f4c3a] bg-[#e6f0ec]/45"
                              : "hover:bg-[#f1f5f9]"
                          }`}
                        >
                          <td className="px-4 py-1.5 font-mono font-bold text-[#0f172a]">
                            {c.partyId}
                          </td>
                          <td className="px-4 py-1.5 font-medium text-[#0f172a]">
                            <div>{c.legalName}</div>
                            <div className="font-mono text-[11px] text-[#64748b]">
                              {c.taxOrIdRef}
                            </div>
                          </td>
                          <td className="px-4 py-1.5 font-mono text-[#334155]">
                            {c.partyType}
                          </td>
                          <td className="px-4 py-1.5 font-mono text-[#334155]">
                            {c.officeId}{" "}
                            <span className="text-[#64748b]">
                              {c.officeHierarchy}
                            </span>
                          </td>
                          <td className="px-4 py-1.5 font-mono text-[11px] text-[#334155]">
                            {c.solvencyStatus}
                          </td>
                          <td className="px-4 py-1.5">
                            <StatusBadge status={c.kycStatus} />
                          </td>
                          <td className="px-4 py-1.5 text-right">
                            <button
                              type="button"
                              onClick={() => {
                                setSelectedClientId(c.partyId);
                                setTransitionSolvency(c.solvencyStatus);
                              }}
                              className={`rounded-md border px-2.5 py-1 text-[11px] font-medium transition ${
                                isSelected
                                  ? "border-[#0f4c3a] bg-[#0f4c3a] text-white"
                                  : "border-[#ced4da] bg-white text-[#334155] hover:bg-[#f1f5f9]"
                              }`}
                            >
                              {isSelected ? "Selected" : "Inspect"}
                            </button>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* TAB 3: VERIFIED SUPPLIERS */}
      {activeTab === "suppliers" && (
        <div className="space-y-5">
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
            {/* Onboard Supplier Form */}
            <form
              onSubmit={handleCreateSupplier}
              className="o_form_sheet space-y-3.5"
            >
              <div className="flex items-center justify-between border-b border-[#dee2e6] pb-3">
                <div className="flex items-center gap-2">
                  <Plus className="h-4 w-4 text-[#0f4c3a]" />
                  <h2 className="text-sm font-semibold text-[#0f172a]">
                    Onboard Commodity Supplier
                  </h2>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1">
                  <label
                    htmlFor="input-supplier-id"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Supplier ID (optional)
                  </label>
                  <input
                    id="input-supplier-id"
                    type="text"
                    value={supPartyId}
                    onChange={(e) => setSupPartyId(e.target.value)}
                    placeholder="SUP-001"
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-supplier-office"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Owning Branch
                  </label>
                  <select
                    id="input-supplier-office"
                    value={supOfficeId}
                    onChange={(e) => setSupOfficeId(e.target.value)}
                    className="w-full max-w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    {activeOffices.map((o) => (
                      <option key={o.officeId} value={o.officeId}>
                        {o.officeId} — {o.name}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1">
                  <label
                    htmlFor="input-supplier-name"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Supplier Legal Name
                  </label>
                  <input
                    id="input-supplier-name"
                    type="text"
                    required
                    value={supLegalName}
                    onChange={(e) => setSupLegalName(e.target.value)}
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-supplier-tax"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Tax / Registration Ref
                  </label>
                  <input
                    id="input-supplier-tax"
                    type="text"
                    required
                    value={supTaxId}
                    onChange={(e) => setSupTaxId(e.target.value)}
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1">
                  <label
                    htmlFor="input-supplier-license"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Trade License Ref
                  </label>
                  <input
                    id="input-supplier-license"
                    type="text"
                    required
                    value={supTradeLicense}
                    onChange={(e) => setSupTradeLicense(e.target.value)}
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-supplier-bank"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Settlement Bank Ref / IBAN
                  </label>
                  <input
                    id="input-supplier-bank"
                    type="text"
                    required
                    value={supBankRef}
                    onChange={(e) => setSupBankRef(e.target.value)}
                    className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  />
                </div>
              </div>

              <div className="space-y-1">
                <label
                  htmlFor="input-supplier-categories"
                  className="text-xs font-medium text-[#334155]"
                >
                  Allowed Commodity Categories (comma-separated)
                </label>
                <input
                  id="input-supplier-categories"
                  type="text"
                  required
                  value={supCategories}
                  onChange={(e) => setSupCategories(e.target.value)}
                  placeholder="ELECTRONICS, AGRICULTURE, VEHICLES"
                  className="w-full rounded-md border border-[#ced4da] px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                />
              </div>

              <button
                id="btn-create-supplier"
                type="submit"
                disabled={isPending || activeOffices.length === 0}
                className="w-full rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-medium text-white transition hover:bg-[#0a3629] disabled:opacity-50"
              >
                Register Supplier
              </button>
            </form>

            {/* 4-Eyes Verification Console */}
            <div className="o_form_sheet flex flex-col justify-between space-y-4">
              <div className="space-y-3">
                <div className="flex items-center justify-between border-b border-[#dee2e6] pb-3">
                  <div className="flex items-center gap-2">
                    <ShieldCheck className="h-4 w-4 text-[#0f4c3a]" />
                    <h2 className="text-sm font-semibold text-[#0f172a]">
                      4-Eyes Supplier Verification Console
                    </h2>
                  </div>
                </div>

                {!selectedSupplier ? (
                  <div className="rounded-lg border border-dashed border-[#ced4da] p-6 text-center text-xs text-[#334155]">
                    Onboard a supplier to run 4-eyes compliance verification for
                    Murabaha procurement eligibility.
                  </div>
                ) : (
                  <>
                    <div className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] p-3 text-xs">
                      <div className="flex flex-wrap items-center justify-between gap-2">
                        <span className="font-mono font-bold text-[#0f172a]">
                          {selectedSupplier.partyId} — {selectedSupplier.legalName}
                        </span>
                        <span data-testid="selected-supplier-verif-status">
                          <StatusBadge
                            status={
                              selectedSupplier.supplierProfile
                                ?.verificationStatus ?? "UNVERIFIED"
                            }
                          />
                        </span>
                      </div>
                      <div className="mt-2 grid grid-cols-2 gap-2 font-mono text-[11px] text-[#334155]">
                        <div>
                          Creator: <strong>{selectedSupplier.createdByUserId}</strong>
                        </div>
                        <div>
                          Active Actor: <strong>{data.actorId}</strong>
                        </div>
                        <div>
                          KYC Status: <strong>{selectedSupplier.kycStatus}</strong>
                        </div>
                        <div>
                          Verified By:{" "}
                          <strong>
                            {selectedSupplier.supplierProfile?.verifiedByUserId ??
                              "—"}
                          </strong>
                        </div>
                      </div>
                    </div>

                    <div className="space-y-1">
                      <label
                        htmlFor="input-verify-notes"
                        className="text-xs font-medium text-[#334155]"
                      >
                        Verification / Compliance Notes
                      </label>
                      <input
                        id="input-verify-notes"
                        type="text"
                        value={verifyNotes}
                        onChange={(e) => setVerifyNotes(e.target.value)}
                        placeholder="Trade license and bank settlement verification notes"
                        className="w-full rounded-md border border-[#ced4da] px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                      />
                    </div>

                    {selectedSupplier.createdByUserId === data.actorId && (
                      <p className="rounded-md border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-900">
                        4-Eyes Separation of Duties: You onboarded this supplier ({data.actorId}). Switch to a Checker role in the top bar to complete verification.
                      </p>
                    )}

                    <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
                      <button
                        id="btn-verify-supplier"
                        type="button"
                        disabled={
                          isPending ||
                          selectedSupplier.createdByUserId === data.actorId
                        }
                        onClick={() =>
                          handleVerifySupplier(selectedSupplier, "VERIFIED")
                        }
                        className="rounded-md bg-[#0f4c3a] px-3 py-2 text-xs font-medium text-white transition hover:bg-[#0a3629] disabled:cursor-not-allowed disabled:opacity-50"
                      >
                        Verify Supplier
                      </button>
                      <button
                        id="btn-suspend-supplier"
                        type="button"
                        disabled={
                          isPending ||
                          selectedSupplier.createdByUserId === data.actorId
                        }
                        onClick={() =>
                          handleVerifySupplier(selectedSupplier, "SUSPENDED")
                        }
                        className="rounded-md border border-orange-300 bg-orange-50 px-3 py-2 text-xs font-semibold text-orange-900 transition hover:bg-orange-100 disabled:cursor-not-allowed disabled:opacity-50"
                      >
                        Suspend
                      </button>
                      <button
                        id="btn-blacklist-supplier"
                        type="button"
                        disabled={
                          isPending ||
                          selectedSupplier.createdByUserId === data.actorId
                        }
                        onClick={() =>
                          handleVerifySupplier(selectedSupplier, "BLACKLISTED")
                        }
                        className="rounded-md border border-rose-300 bg-rose-50 px-3 py-2 text-xs font-semibold text-rose-900 transition hover:bg-rose-100 disabled:cursor-not-allowed disabled:opacity-50"
                      >
                        Blacklist
                      </button>
                    </div>
                  </>
                )}
              </div>
            </div>
          </div>

          {/* Supplier Directory Table */}
          <div className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white">
            <div className="border-b border-[#dee2e6] bg-[#f8f9fa] px-5 py-3">
              <h2 className="text-sm font-semibold text-[#0f172a]">
                Registered Commodity Suppliers
              </h2>
            </div>
            <div className="max-h-[540px] overflow-auto">
              <table className="w-full text-left text-xs">
                <thead className="sticky top-0 z-10 border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr className="h-[40px]">
                    <th className="px-4 py-0">Supplier ID</th>
                    <th className="px-4 py-0">Legal Name &amp; License</th>
                    <th className="px-4 py-0">Settlement Bank</th>
                    <th className="px-4 py-0">Categories</th>
                    <th className="px-4 py-0">KYC</th>
                    <th className="px-4 py-0">Verification</th>
                    <th className="px-4 py-0 text-right">Select</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {suppliers.length === 0 ? (
                    <tr>
                      <td
                        colSpan={7}
                        className="px-4 py-8 text-center text-[#64748b]"
                      >
                        No suppliers registered yet. Onboard a supplier above to
                        begin 4-eyes verification.
                      </td>
                    </tr>
                  ) : (
                    suppliers.map((s) => {
                      const isSelected =
                        s.partyId === effectiveSelectedSupplierId;
                      const verif =
                        s.supplierProfile?.verificationStatus ?? "UNVERIFIED";
                      return (
                        <tr
                          key={s.partyId}
                          data-testid={`supplier-row-${s.partyId}`}
                          className={`h-[40px] transition-colors ${
                            isSelected
                              ? "border-l-4 border-l-[#0f4c3a] bg-[#e6f0ec]/45"
                              : "hover:bg-[#f1f5f9]"
                          }`}
                        >
                          <td className="px-4 py-1.5 font-mono font-bold text-[#0f172a]">
                            {s.partyId}
                          </td>
                          <td className="px-4 py-1.5">
                            <div className="font-medium text-[#0f172a]">
                              {s.legalName}
                            </div>
                            <div className="font-mono text-[11px] text-[#64748b]">
                              {s.supplierProfile?.tradeLicenseRef} · {s.officeId}
                            </div>
                          </td>
                          <td className="px-4 py-1.5 font-mono text-[#334155]">
                            {s.supplierProfile?.settlementBankRef}
                          </td>
                          <td className="px-4 py-1.5 font-mono text-[11px] text-[#334155]">
                            {s.supplierProfile?.allowedCommodityCategories.join(
                              ", "
                            )}
                          </td>
                          <td className="px-4 py-1.5">
                            <StatusBadge status={s.kycStatus} />
                          </td>
                          <td className="px-4 py-1.5">
                            <StatusBadge status={verif} />
                          </td>
                          <td className="px-4 py-1.5 text-right">
                            <button
                              type="button"
                              onClick={() => setSelectedSupplierId(s.partyId)}
                              className={`rounded-md border px-2.5 py-1 text-[11px] font-medium transition ${
                                isSelected
                                  ? "border-[#0f4c3a] bg-[#0f4c3a] text-white"
                                  : "border-[#ced4da] bg-white text-[#334155] hover:bg-[#f1f5f9]"
                              }`}
                            >
                              {isSelected ? "Selected" : "Manage"}
                            </button>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}
      </div>
    </motion.div>
  );
}
