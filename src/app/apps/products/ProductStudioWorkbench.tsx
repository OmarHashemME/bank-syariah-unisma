"use client";

import { useMemo, useRef, useState, useTransition } from "react";
import {
  AlertTriangle,
  ArrowRight,
  CheckCircle2,
  Database,
  History,
  Layers,
  LayoutDashboard,
  Play,
  Save,
  ShieldAlert,
  ShieldCheck,
  Sliders,
  X,
} from "lucide-react";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import type { AssetCode } from "@/lib/money";
import type {
  BusinessDayStatus,
  DemoActorId,
  DemoActorRole,
} from "@/lib/registry/app-registry";
import {
  getProductRevisionsAction,
  getProductStudioDataAction,
  seedDefaultProductMappingsAction,
  simulateResolveProductGlAction,
  upsertProductMappingAction,
} from "./actions";

export type AccountingRegimeDto =
  | "CASH_BASED"
  | "ACCRUAL_PERIODIC"
  | "ACCRUAL_UPFRONT";

export type ProductDomainTypeDto =
  | "DEPOSIT_WADIAH"
  | "CUSTODY_METAL"
  | "PROCUREMENT"
  | "TELLER_VAULT"
  | "MURABAHA"
  | "SALAM"
  | "INVESTMENT_POOL_SYIRKAH"
  | "MEMBER_SHARES";

export type ProductLifecycleStatusDto =
  | "DRAFT"
  | "ACTIVE"
  | "DEPRECATED"
  | "ARCHIVED";

export type PaymentChannelCodeDto =
  | "CASH_VAULT"
  | "TELLER"
  | "WIRE"
  | "DEPOSIT_AUTO";

export type ChargeOverrideCodeDto =
  | "TAZIR"
  | "TAWIDH"
  | "SERVICE_FEE"
  | "CUSTODY_FEE";

export interface ProductGlMappingDto {
  productCode: string;
  displayName: string;
  domainType: ProductDomainTypeDto;
  primaryAsset: AssetCode;
  supportedAssets: AssetCode[];
  accountingRegime: AccountingRegimeDto;
  status: ProductLifecycleStatusDto;
  roleBindings: Record<string, string | undefined>;
  paymentTypeOverrides: Record<string, string | undefined>;
  chargeOverrides: Record<string, string | undefined>;
  updatedByUserId: string;
  updatedAtUtc: string;
  createdAtUtc: string;
  version: number;
}

export interface ProductValidationIssueDto {
  field: string;
  code: string;
  message: string;
}

export interface ProductValidationSummaryDto {
  productCode: string;
  valid: boolean;
  issues: ProductValidationIssueDto[];
  boundRoleCount: number;
  requiredRoleCount: number;
}

export interface StudioGlAccountDto {
  glCode: string;
  name: string;
  classification: string;
  usage: "HEADER" | "DETAIL";
  normalSide: "DEBIT" | "CREDIT";
  disabled: boolean;
  allowedAssets: string[];
}

export interface ProductRevisionDto {
  revisionId: string;
  productCode: string;
  version: number;
  changedByUserId: string;
  changeReason: string;
  recordedAtUtc: string;
  snapshot: ProductGlMappingDto;
}

export interface ProductStudioWorkbenchState {
  readonly tenantId: string;
  readonly epochId: string;
  readonly officeId: string;
  readonly actorId: DemoActorId;
  readonly role: DemoActorRole;
  readonly businessDate: string;
  readonly dayStatus: BusinessDayStatus;
  readonly allowNeutralComparisonMode: boolean;
  readonly products: ProductGlMappingDto[];
  readonly validations: Record<string, ProductValidationSummaryDto>;
  readonly glAccounts: StudioGlAccountDto[];
}

type StudioTab = "OVERVIEW" | "CATALOG" | "EDITOR" | "SIMULATOR";

interface FeedbackBanner {
  type: "success" | "error";
  code?: string;
  message: string;
}

interface SimulationOutput {
  resolved: {
    glCode: string;
    glName: string;
    classification: string;
    normalBalance: string;
    resolutionSource:
      | "CHARGE_OVERRIDE"
      | "PAYMENT_TYPE_OVERRIDE"
      | "BASE_ROLE";
    resolvedFromKey: string;
    productCode: string;
    productVersion: number;
  };
  accountingRegime: string;
  executionPath: "TRANSACTION" | "STANDALONE";
}

const DOMAIN_ROLES_MAP: Readonly<Record<ProductDomainTypeDto, readonly string[]>> =
  {
    DEPOSIT_WADIAH: [
      "FUND_SOURCE",
      "TELLER_CASH",
      "DEPOSIT_CONTROL",
      "HOLD_ESCROW",
      "FEE_INCOME",
    ],
    CUSTODY_METAL: [
      "VAULT_BULLION",
      "CUSTODY_LIABILITY",
      "HOLD_ESCROW",
      "OPENING_CONTRA",
      "FEE_INCOME",
    ],
    PROCUREMENT: [
      "FUND_SOURCE",
      "INVENTORY_ASSET",
      "GOODS_IN_TRANSIT",
      "SUPPLIER_PAYABLE",
    ],
    TELLER_VAULT: [
      "VAULT_CASH",
      "TELLER_CASH",
      "CASH_VARIANCE",
      "CAPITAL_FUNDING_CONTRA",
    ],
    MURABAHA: [
      "FUND_SOURCE",
      "INVENTORY_ASSET",
      "RECEIVABLE_CONTROL",
      "DEFERRED_MARGIN_RECV",
      "OVERDUE_RECEIVABLE",
      "TAWIDH_RECEIVABLE",
      "UNEARNED_MARGIN",
      "OVERPAYMENT_SUSPENSE",
      "RECOGNIZED_MARGIN_INCOME",
      "LOSS_ALLOWANCE",
      "PROVISION_EXPENSE",
      "WRITE_OFF_EXPENSE",
      "BAD_DEBT_RECOVERY",
      "CHARITY_TAZIR_POOL",
      "TAWIDH_RECOVERY_INCOME",
      "FEE_INCOME",
    ],
    SALAM: [
      "FUND_SOURCE",
      "SALAM_ADVANCE",
      "SALAM_SPEC_CONTROL",
      "SALAM_SPEC_MEMO",
      "SALAM_INVENTORY",
      "SALAM_TRADING_GAIN",
      "OPERATING_LOSS_EXPENSE",
      "MULTI_ASSET_BRIDGE",
    ],
    INVESTMENT_POOL_SYIRKAH: [
      "FUND_SOURCE",
      "TEMP_SYIRKAH_POOL",
      "PROFIT_DIST_EXPENSE",
      "DIST_CLEARING",
    ],
    MEMBER_SHARES: [
      "FUND_SOURCE",
      "EQUITY_PAID_IN",
      "EQUITY_DIVIDEND_DEBIT",
      "DIST_CLEARING",
    ],
  };

const PAYMENT_CHANNELS: readonly PaymentChannelCodeDto[] = [
  "CASH_VAULT",
  "TELLER",
  "WIRE",
  "DEPOSIT_AUTO",
];

const CHARGE_CODES: readonly ChargeOverrideCodeDto[] = [
  "TAZIR",
  "TAWIDH",
  "SERVICE_FEE",
  "CUSTODY_FEE",
];

const ROLE_EXPECTED_CLASS: Readonly<Record<string, string>> = {
  FUND_SOURCE: "ASSET",
  TELLER_CASH: "ASSET",
  VAULT_CASH: "ASSET",
  VAULT_BULLION: "ASSET",
  DEPOSIT_CONTROL: "LIABILITY",
  CUSTODY_LIABILITY: "LIABILITY",
  HOLD_ESCROW: "LIABILITY",
  OPENING_CONTRA: "ASSET",
  FEE_INCOME: "INCOME",
  INVENTORY_ASSET: "ASSET",
  GOODS_IN_TRANSIT: "ASSET",
  SUPPLIER_PAYABLE: "LIABILITY",
  CASH_VARIANCE: "EXPENSE",
  CAPITAL_FUNDING_CONTRA: "EQUITY",
  RECEIVABLE_CONTROL: "ASSET",
  DEFERRED_MARGIN_RECV: "ASSET",
  OVERDUE_RECEIVABLE: "ASSET",
  TAWIDH_RECEIVABLE: "ASSET",
  UNEARNED_MARGIN: "LIABILITY",
  OVERPAYMENT_SUSPENSE: "LIABILITY",
  RECOGNIZED_MARGIN_INCOME: "INCOME",
  LOSS_ALLOWANCE: "ASSET (CONTRA)",
  PROVISION_EXPENSE: "EXPENSE",
  WRITE_OFF_EXPENSE: "EXPENSE",
  BAD_DEBT_RECOVERY: "INCOME",
  CHARITY_TAZIR_POOL: "LIABILITY (2410/2420)",
  TAWIDH_RECOVERY_INCOME: "INCOME",
  SALAM_ADVANCE: "ASSET",
  SALAM_SPEC_CONTROL: "ASSET",
  SALAM_SPEC_MEMO: "OFF_BALANCE_SHEET",
  SALAM_INVENTORY: "ASSET",
  SALAM_TRADING_GAIN: "INCOME",
  OPERATING_LOSS_EXPENSE: "EXPENSE",
  MULTI_ASSET_BRIDGE: "ASSET",
  TEMP_SYIRKAH_POOL: "EQUITY",
  PROFIT_DIST_EXPENSE: "EXPENSE",
  DIST_CLEARING: "LIABILITY",
  EQUITY_PAID_IN: "EQUITY",
  EQUITY_DIVIDEND_DEBIT: "EQUITY",
};

interface ProductStudioWorkbenchProps {
  initialData: ProductStudioWorkbenchState;
  initialError?: string | null;
}

export function ProductStudioWorkbench({
  initialData,
  initialError,
}: ProductStudioWorkbenchProps) {
  const inFlightRef = useRef(false);
  const [isPending, startTransition] = useTransition();
  const [state, setState] = useState<ProductStudioWorkbenchState>(initialData);
  const [activeTab, setActiveTab] = useState<StudioTab>("OVERVIEW");
  useSyncAppSubMenu(activeTab, setActiveTab);
  const [feedback, setFeedback] = useState<FeedbackBanner | null>(
    initialError ? { type: "error", message: initialError } : null
  );

  // Editor state
  const firstProduct = initialData.products[0] ?? null;
  const [selectedCode, setSelectedCode] = useState<string>(
    firstProduct?.productCode ?? "MRB-RETAIL-01"
  );
  const [editDisplayName, setEditDisplayName] = useState<string>(
    firstProduct?.displayName ?? ""
  );
  const [editRegime, setEditRegime] = useState<AccountingRegimeDto>(
    firstProduct?.accountingRegime ?? "ACCRUAL_PERIODIC"
  );
  const [editStatus, setEditStatus] = useState<ProductLifecycleStatusDto>(
    firstProduct?.status ?? "ACTIVE"
  );
  const [editRoleBindings, setEditRoleBindings] = useState<
    Record<string, string>
  >(
    firstProduct
      ? Object.fromEntries(
          Object.entries(firstProduct.roleBindings).map(([k, v]) => [
            k,
            v ?? "",
          ])
        )
      : {}
  );
  const [editPaymentOverrides, setEditPaymentOverrides] = useState<
    Record<string, string>
  >(
    firstProduct
      ? Object.fromEntries(
          Object.entries(firstProduct.paymentTypeOverrides).map(([k, v]) => [
            k,
            v ?? "",
          ])
        )
      : {}
  );
  const [editChargeOverrides, setEditChargeOverrides] = useState<
    Record<string, string>
  >(
    firstProduct
      ? Object.fromEntries(
          Object.entries(firstProduct.chargeOverrides).map(([k, v]) => [
            k,
            v ?? "",
          ])
        )
      : {}
  );
  const [editChangeReason, setEditChangeReason] = useState<string>(
    "Studio product-to-GL mapping review"
  );
  const [revisions, setRevisions] = useState<ProductRevisionDto[]>([]);
  const [showRevisions, setShowRevisions] = useState<boolean>(false);

  // Simulator state
  const [simProductCode, setSimProductCode] = useState<string>(
    firstProduct?.productCode ?? "MRB-RETAIL-01"
  );
  const [simRole, setSimRole] = useState<string>("FUND_SOURCE");
  const [simPaymentType, setSimPaymentType] = useState<
    PaymentChannelCodeDto | ""
  >("");
  const [simChargeCode, setSimChargeCode] = useState<
    ChargeOverrideCodeDto | ""
  >("");
  const [simAssetCode, setSimAssetCode] = useState<AssetCode | "">("");
  const [simPath, setSimPath] = useState<"TRANSACTION" | "STANDALONE">(
    "TRANSACTION"
  );
  const [simResult, setSimResult] = useState<SimulationOutput | null>(null);
  const [simError, setSimError] = useState<{
    code?: string;
    message: string;
  } | null>(null);

  const glByCode = useMemo(() => {
    const map = new Map<string, StudioGlAccountDto>();
    for (const g of state.glAccounts) {
      map.set(g.glCode, g);
    }
    return map;
  }, [state.glAccounts]);

  const detailGlCount = useMemo(
    () => state.glAccounts.filter((g) => g.usage === "DETAIL").length,
    [state.glAccounts]
  );

  const selectedProduct = useMemo(
    () => state.products.find((p) => p.productCode === selectedCode) ?? null,
    [state.products, selectedCode]
  );

  const simProduct = useMemo(
    () => state.products.find((p) => p.productCode === simProductCode) ?? null,
    [state.products, simProductCode]
  );

  const validProductCount = useMemo(
    () =>
      state.products.filter(
        (p) => state.validations[p.productCode]?.valid === true
      ).length,
    [state.products, state.validations]
  );

  const totalIssuesCount = useMemo(
    () =>
      state.products.reduce(
        (acc, p) => acc + (state.validations[p.productCode]?.issues.length ?? 0),
        0
      ),
    [state.products, state.validations]
  );

  const loadProductIntoEditor = (prod: ProductGlMappingDto) => {
    setSelectedCode(prod.productCode);
    setEditDisplayName(prod.displayName);
    setEditRegime(prod.accountingRegime);
    setEditStatus(prod.status);
    setEditRoleBindings(
      Object.fromEntries(
        Object.entries(prod.roleBindings).map(([k, v]) => [k, v ?? ""])
      )
    );
    setEditPaymentOverrides(
      Object.fromEntries(
        Object.entries(prod.paymentTypeOverrides).map(([k, v]) => [k, v ?? ""])
      )
    );
    setEditChargeOverrides(
      Object.fromEntries(
        Object.entries(prod.chargeOverrides).map(([k, v]) => [k, v ?? ""])
      )
    );
    setShowRevisions(false);
    setRevisions([]);
  };

  const reloadStudio = (preferredCode?: string) => {
    startTransition(async () => {
      try {
        const res = await getProductStudioDataAction();
        if (res.ok) {
          const next = res.data as unknown as ProductStudioWorkbenchState;
          setState(next);
          const target =
            next.products.find(
              (p) => p.productCode === (preferredCode ?? selectedCode)
            ) ?? next.products[0];
          if (target) {
            loadProductIntoEditor(target);
            if (
              !next.products.some((p) => p.productCode === simProductCode)
            ) {
              setSimProductCode(target.productCode);
            }
          }
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error while refreshing studio: ${err.message}`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      }
    });
  };

  const handleSeedProducts = () => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await seedDefaultProductMappingsAction();
        if (res.ok) {
          setFeedback({
            type: "success",
            message: `Canonical 8-product matrix ready (${res.data.seededCount} newly seeded, ${res.data.existingCount} existing).`,
          });
          reloadStudio("MRB-RETAIL-01");
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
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
  };

  const handleSaveMapping = (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedProduct || inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);

    startTransition(async () => {
      try {
        const cleanRoles: Record<string, string> = {};
        for (const [k, v] of Object.entries(editRoleBindings)) {
          if (v && v.trim()) cleanRoles[k] = v.trim();
        }
        const cleanPay: Record<string, string> = {};
        for (const [k, v] of Object.entries(editPaymentOverrides)) {
          if (v && v.trim()) cleanPay[k] = v.trim();
        }
        const cleanChg: Record<string, string> = {};
        for (const [k, v] of Object.entries(editChargeOverrides)) {
          if (v && v.trim()) cleanChg[k] = v.trim();
        }

        const res = await upsertProductMappingAction({
          productCode: selectedProduct.productCode,
          displayName: editDisplayName,
          domainType: selectedProduct.domainType,
          primaryAsset: selectedProduct.primaryAsset,
          supportedAssets: selectedProduct.supportedAssets,
          accountingRegime: editRegime,
          status: editStatus,
          roleBindings: cleanRoles as never,
          paymentTypeOverrides: cleanPay as never,
          chargeOverrides: cleanChg as never,
          changeReason: editChangeReason || "Studio mapping update",
          expectedVersion: selectedProduct.version,
          idempotencyKey: crypto.randomUUID(),
        });

        if (res.ok) {
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              type: "success",
              message: `Mapping update ${res.data.commandId} staged as AWAITING_APPROVAL in Governance & COB.`,
            });
          } else {
            setFeedback({
              type: "success",
              message: `Saved ${selectedProduct.productCode} v${res.data.mapping?.version ?? selectedProduct.version + 1} (${res.data.commandId}). Immutable revision recorded.`,
            });
          }
          reloadStudio(selectedProduct.productCode);
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
        if (typeof window !== "undefined") {
          window.scrollTo({ top: 0, behavior: "smooth" });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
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
  };

  const handleLoadRevisions = () => {
    if (!selectedProduct) return;
    startTransition(async () => {
      try {
        const res = await getProductRevisionsAction(selectedProduct.productCode);
        if (res.ok) {
          setRevisions(res.data as unknown as ProductRevisionDto[]);
          setShowRevisions(true);
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error loading revisions: ${err.message}`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      }
    });
  };

  const runSimulation = (override?: {
    productCode?: string;
    role?: string;
    paymentType?: PaymentChannelCodeDto | "";
    chargeCode?: ChargeOverrideCodeDto | "";
    assetCode?: AssetCode | "";
    executionPath?: "TRANSACTION" | "STANDALONE";
  }) => {
    const productCode = override?.productCode ?? simProductCode;
    const role = override?.role ?? simRole;
    const paymentType =
      override?.paymentType !== undefined
        ? override.paymentType
        : simPaymentType;
    const chargeCode =
      override?.chargeCode !== undefined ? override.chargeCode : simChargeCode;
    const assetCode =
      override?.assetCode !== undefined ? override.assetCode : simAssetCode;
    const executionPath = override?.executionPath ?? simPath;

    setSimProductCode(productCode);
    setSimRole(role);
    setSimPaymentType(paymentType);
    setSimChargeCode(chargeCode);
    setSimAssetCode(assetCode);
    setSimPath(executionPath);
    setSimError(null);
    setSimResult(null);

    startTransition(async () => {
      try {
        const res = await simulateResolveProductGlAction({
          productCode,
          role: role as never,
          paymentType,
          chargeCode,
          assetCode,
          executionPath,
        });
        if (res.ok) {
          setSimResult(res.data);
        } else {
          setSimError({ code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setSimError({
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error running simulation: ${err.message}`
              : "Network/server error — refresh before retrying.",
        });
      }
    });
  };

  const editorRolesList = useMemo(() => {
    if (!selectedProduct) return [];
    const base = DOMAIN_ROLES_MAP[selectedProduct.domainType] ?? [];
    const extra = Object.keys(editRoleBindings).filter(
      (r) => !base.includes(r)
    );
    return [...base, ...extra];
  }, [selectedProduct, editRoleBindings]);

  const simulatorRoleOptions = useMemo(() => {
    if (!simProduct) return Object.keys(ROLE_EXPECTED_CLASS);
    const domainRoles = DOMAIN_ROLES_MAP[simProduct.domainType] ?? [];
    return Array.from(
      new Set([
        ...domainRoles,
        ...Object.keys(simProduct.roleBindings),
      ])
    );
  }, [simProduct]);

  return (
    <div className="min-h-full bg-[#f8f9fa] text-[#0f172a]">
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          { label: "Product GL Studio" },
          {
            label:
              activeTab === "OVERVIEW"
                ? "Overview"
                : activeTab === "CATALOG"
                  ? "Catalog"
                  : activeTab === "EDITOR"
                    ? "GL Editor"
                    : "Simulator",
          },
        ]}
        primaryActionLabel={
          activeTab === "SIMULATOR" ? "Back to Overview" : "Open Simulator"
        }
        onPrimaryAction={() =>
          setActiveTab(activeTab === "SIMULATOR" ? "OVERVIEW" : "SIMULATOR")
        }
        rightSlot={
          state.products.length < 8 ? (
            <button
              type="button"
              onClick={handleSeedProducts}
              disabled={isPending}
              className="inline-flex h-[34px] items-center gap-1.5 rounded-md border border-[#ced4da] bg-white px-3 text-xs font-medium text-[#334155] transition-colors hover:bg-[#f1f5f9] disabled:opacity-50"
            >
              <Database className="h-3.5 w-3.5" />
              Seed 8 Products ({state.products.length}/8)
            </button>
          ) : undefined
        }
      />

      <div className="space-y-5 p-4 md:p-6">
        {/* Feedback Banner */}
        {feedback && (
          <div
            role="alert"
            className={`flex items-start justify-between gap-3 rounded-lg border px-4 py-3 text-xs ${
              feedback.type === "error"
                ? "border-rose-200 bg-rose-50 text-rose-900"
                : "border-[#0f4c3a]/25 bg-[#e6f0ec] text-[#0f4c3a]"
            }`}
          >
            <div className="flex min-w-0 flex-1 items-start gap-2.5">
              {feedback.type === "error" ? (
                <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-rose-600" />
              ) : (
                <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[#0f4c3a]" />
              )}
              <div className="min-w-0 flex-1 space-y-0.5 break-words">
                {feedback.code && (
                  <span className="mr-2 font-mono font-semibold break-all">
                    [{feedback.code}]
                  </span>
                )}
                <span>{feedback.message}</span>
              </div>
            </div>
            <button
              type="button"
              onClick={() => setFeedback(null)}
              className="text-[#334155] hover:text-[#0f172a]"
              aria-label="Dismiss notification"
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        )}

        {/* Underline Tab Bar (mobile/tablet only; desktop uses Odoo 19 top bar sub-menus) */}
        <div className="border-b border-[#dee2e6] lg:hidden">
          <div
            role="tablist"
            aria-label="Product GL Studio tabs"
            className="flex w-full flex-wrap items-center gap-1"
          >
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "OVERVIEW"}
              onClick={() => setActiveTab("OVERVIEW")}
              className={`inline-flex items-center gap-1.5 border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "OVERVIEW"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              <LayoutDashboard className="h-3.5 w-3.5" />
              Overview
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "CATALOG"}
              onClick={() => setActiveTab("CATALOG")}
              className={`border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "CATALOG"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              Product Catalog ({state.products.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "EDITOR"}
              onClick={() => {
                if (selectedProduct) loadProductIntoEditor(selectedProduct);
                setActiveTab("EDITOR");
              }}
              className={`border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "EDITOR"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              Role-to-GL Matrix Editor
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "SIMULATOR"}
              onClick={() => setActiveTab("SIMULATOR")}
              className={`border-b-2 px-3.5 py-2.5 text-xs font-medium transition-colors whitespace-nowrap ${
                activeTab === "SIMULATOR"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              Live Resolution Simulator
            </button>
          </div>
        </div>

        {/* OVERVIEW LANDING TAB */}
        {activeTab === "OVERVIEW" && (
          <div className="space-y-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="text-xs font-medium text-[#495057]">Configured Products</div>
                <div className="mizan-tabular mt-1.5 font-mono text-xl font-bold text-[#0f172a]">
                  {state.products.length} / 8
                </div>
                <div className="mizan-tabular mt-1 text-xs text-[#5b646c]">
                  {state.products.filter((p) => p.status === "ACTIVE").length} active for posting
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="text-xs font-medium text-[#495057]">COA Binding Health</div>
                <div
                  className={`mizan-tabular mt-1.5 font-mono text-xl font-bold ${
                    state.products.length > 0 && totalIssuesCount === 0
                      ? "text-[#0f4c3a]"
                      : state.products.length === 0
                        ? "text-[#334155]"
                        : "text-rose-700"
                  }`}
                >
                  {state.products.length === 0
                    ? "UNSEEDED"
                    : totalIssuesCount === 0
                      ? "ALL VALID"
                      : `${totalIssuesCount} ISSUE(S)`}
                </div>
                <div className="mizan-tabular mt-1 text-xs text-[#5b646c]">
                  {validProductCount} of {state.products.length} products valid
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="text-xs font-medium text-[#495057]">Shariah Regime Lock</div>
                <div
                  className={`mt-1.5 font-mono text-xl font-bold ${
                    state.allowNeutralComparisonMode ? "text-amber-700" : "text-[#0f4c3a]"
                  }`}
                >
                  {state.allowNeutralComparisonMode ? "NEUTRAL" : "ENFORCED"}
                </div>
                <div className="mt-1 text-xs text-[#5b646c]">
                  Blocks Murabaha upfront accrual
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="text-xs font-medium text-[#495057]">Active COA Targets</div>
                <div className="mizan-tabular mt-1.5 font-mono text-xl font-bold text-[#0f172a]">
                  {detailGlCount} DETAIL
                </div>
                <div className="mizan-tabular mt-1 text-xs text-[#5b646c]">
                  {state.glAccounts.length} total accounts in epoch
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
                <div className="flex items-center justify-between gap-2 border-b border-[#e9ecef] pb-3">
                  <div>
                    <h2 className="text-sm font-bold text-[#0f172a]">Product Registry Health</h2>
                    <p className="text-xs text-[#5b646c]">
                      All configured banking products &amp; accounting regimes ({state.businessDate})
                    </p>
                  </div>
                  <StatusBadge
                    status={state.allowNeutralComparisonMode ? "NEUTRAL" : "ENFORCED"}
                    tone={state.allowNeutralComparisonMode ? "warning" : "success"}
                    label={state.allowNeutralComparisonMode ? "NEUTRAL" : "SHARIAH LOCK"}
                  />
                </div>
                <div className="mt-3 overflow-x-auto">
                  <table className="w-full text-left text-xs">
                    <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                      <tr>
                        <th className="px-3 py-2">Code</th>
                        <th className="px-3 py-2">Name</th>
                        <th className="px-3 py-2">Regime</th>
                        <th className="px-3 py-2">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#f1f3f5]">
                      {state.products.map((p) => (
                        <tr
                          key={p.productCode}
                          onClick={() => {
                            loadProductIntoEditor(p);
                            setActiveTab("EDITOR");
                          }}
                          className="cursor-pointer hover:bg-[#e6f4f1]/40"
                        >
                          <td className="px-3 py-2 font-mono font-bold text-[#0f4c3a]">{p.productCode}</td>
                          <td className="px-3 py-2 text-[#212529]">{p.displayName}</td>
                          <td className="px-3 py-2 font-mono text-[10.5px] text-[#5b646c]">{p.accountingRegime}</td>
                          <td className="px-3 py-2"><StatusBadge status={p.status} /></td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
                <div className="border-b border-[#e9ecef] pb-3">
                  <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                  <p className="text-xs text-[#5b646c]">Configure or simulate dynamic product-to-GL bindings</p>
                </div>
                <div className="mt-3 space-y-2">
                  {[
                    {
                      tab: "CATALOG" as StudioTab,
                      title: "Product Catalog",
                      desc: `Browse ${state.products.length} product mapping definition(s)`,
                      icon: Layers,
                    },
                    {
                      tab: "EDITOR" as StudioTab,
                      title: "GL Mapping Editor",
                      desc: "Inspect & update role-to-GL bindings with audit reason",
                      icon: Sliders,
                    },
                    {
                      tab: "SIMULATOR" as StudioTab,
                      title: "Posting Simulator",
                      desc: "Dry-run GL resolution for any product, channel & asset",
                      icon: Play,
                    },
                  ].map((action) => {
                    const Icon = action.icon;
                    return (
                      <button
                        key={action.tab}
                        type="button"
                        onClick={() => {
                          if (action.tab === "EDITOR" && selectedProduct) {
                            loadProductIntoEditor(selectedProduct);
                          }
                          setActiveTab(action.tab);
                        }}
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
          </div>
        )}

        {/* TAB 1: PRODUCT CATALOG */}
        {activeTab === "CATALOG" && (
          <div className="space-y-4">
            {state.products.length === 0 ? (
              <div className="o_form_sheet border-dashed border-[#ced4da] px-6 py-12 text-center">
                <Layers className="mx-auto h-8 w-8 text-[#64748b]" />
                <h2 className="mt-3 text-sm font-semibold text-[#0f172a]">
                  No Product-to-GL Mappings Seeded Yet
                </h2>
                <p className="mx-auto mt-1 max-w-md text-xs text-[#334155]">
                  Seed the 8 canonical Islamic banking products (Wadiah, Gold
                  Custody, Procurement, Teller Ops, Murabaha, Salam, Mudharabah
                  Pool, Member Shares) against the 70-account COA.
                </p>
                <button
                  type="button"
                  onClick={handleSeedProducts}
                  disabled={isPending}
                  className="mt-4 inline-flex items-center gap-1.5 rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-medium text-white hover:bg-[#0a3629] disabled:opacity-50"
                >
                  <Database className="h-3.5 w-3.5" />
                  Seed 8 Canonical Products
                </button>
              </div>
            ) : (
              <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
                {state.products.map((prod) => {
                  const val = state.validations[prod.productCode];
                  const isValid = val?.valid ?? false;
                  const payCount = Object.keys(
                    prod.paymentTypeOverrides ?? {}
                  ).length;
                  const chgCount = Object.keys(prod.chargeOverrides ?? {}).length;

                  return (
                    <div
                      key={prod.productCode}
                      className="o_form_sheet flex flex-col justify-between transition-colors hover:border-[#ced4da]"
                    >
                      <div className="space-y-3">
                        <div className="flex items-start justify-between gap-3">
                          <div className="min-w-0">
                            <div className="flex flex-wrap items-center gap-2">
                              <span className="font-mono text-sm font-semibold text-[#0f172a]">
                                {prod.productCode}
                              </span>
                              <span className="mizan-tabular rounded border border-[#dee2e6] bg-[#f8f9fa] px-1.5 py-0.5 font-mono text-[11px] font-medium text-[#334155]">
                                v{prod.version}
                              </span>
                              <StatusBadge status={prod.status} />
                            </div>
                            <h3 className="mt-1 text-sm font-medium text-[#334155]">
                              {prod.displayName}
                            </h3>
                          </div>

                          <div className="shrink-0">
                            <StatusBadge
                              status={isValid ? "VALID" : "FAILED"}
                              tone={isValid ? "success" : "danger"}
                              label={
                                isValid ? "VALID" : `${val?.issues.length ?? 1} ERR`
                              }
                            />
                          </div>
                        </div>

                        <div className="grid grid-cols-2 gap-2 rounded-lg border border-[#dee2e6] bg-[#f8f9fa] px-3 py-2.5 text-xs sm:grid-cols-3">
                          <div>
                            <div className="text-[11px] text-[#64748b]">
                              Domain
                            </div>
                            <div className="mt-0.5 font-mono text-[11px] font-medium text-[#0f172a]">
                              {prod.domainType}
                            </div>
                          </div>
                          <div>
                            <div className="text-[11px] text-[#64748b]">
                              Accounting Rule
                            </div>
                            <div className="mt-0.5 font-mono text-[11px] font-medium text-[#0f172a]">
                              {prod.accountingRegime}
                            </div>
                          </div>
                          <div>
                            <div className="text-[11px] text-[#64748b]">
                              Assets
                            </div>
                            <div className="mt-0.5 flex flex-wrap gap-1">
                              {prod.supportedAssets.map((asset) => (
                                <AssetUnitBadge
                                  key={asset}
                                  assetCode={asset}
                                />
                              ))}
                            </div>
                          </div>
                        </div>

                        <div className="flex flex-wrap items-center gap-x-4 gap-y-1 font-mono text-[11px] text-[#334155]">
                          <span>
                            Roles:{" "}
                            <strong className="mizan-tabular text-[#0f172a]">
                              {val?.boundRoleCount ??
                                Object.keys(prod.roleBindings).length}
                            </strong>{" "}
                            (req {val?.requiredRoleCount ?? 0})
                          </span>
                          <span>
                            Channel Overrides:{" "}
                            <strong className="mizan-tabular text-[#0f172a]">
                              {payCount}
                            </strong>
                          </span>
                          <span>
                            Charge Overrides:{" "}
                            <strong className="mizan-tabular text-[#0f172a]">
                              {chgCount}
                            </strong>
                          </span>
                        </div>

                        {!isValid && val?.issues && val.issues.length > 0 && (
                          <div className="rounded-md border border-rose-200 bg-rose-50 px-3 py-2 text-[11px] text-rose-800">
                            {val.issues[0].field}: {val.issues[0].message}
                          </div>
                        )}
                      </div>

                      <div className="mt-4 flex items-center justify-end gap-2 border-t border-[#dee2e6] pt-3">
                        <button
                          type="button"
                          onClick={() => {
                            setSimProductCode(prod.productCode);
                            const defaultRole =
                              Object.keys(prod.roleBindings)[0] ?? "FUND_SOURCE";
                            setSimRole(defaultRole);
                            setSimPaymentType("");
                            setSimChargeCode("");
                            setSimAssetCode("");
                            setSimResult(null);
                            setSimError(null);
                            setActiveTab("SIMULATOR");
                          }}
                          className="inline-flex items-center gap-1 rounded-md border border-[#ced4da] bg-white px-2.5 py-1.5 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9]"
                        >
                          <Play className="h-3 w-3" />
                          Simulate
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            loadProductIntoEditor(prod);
                            setActiveTab("EDITOR");
                          }}
                          className="inline-flex items-center gap-1 rounded-md bg-[#0f4c3a] px-3 py-1.5 text-xs font-medium text-white hover:bg-[#0a3629]"
                        >
                          <Sliders className="h-3 w-3" />
                          Edit Matrix
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        )}

      {/* TAB 2: ROLE-TO-GL MATRIX EDITOR */}
      {activeTab === "EDITOR" && (
        <div className="space-y-5">
          {state.products.length === 0 ? (
            <div className="o_form_sheet p-8 text-center text-xs text-[#334155]">
              Seed the 8 canonical products first to edit their role-to-GL
              matrices.
            </div>
          ) : (
            <>
              {/* Product Selector Bar */}
              <div className="flex flex-col gap-3 rounded-lg border border-[#dee2e6] bg-white p-4 sm:flex-row sm:items-center sm:justify-between">
                <div className="flex flex-wrap items-center gap-3">
                  <label
                    htmlFor="editor-product-select"
                    className="text-xs font-medium text-[#334155]"
                  >
                    Editing Product
                  </label>
                  <select
                    id="editor-product-select"
                    value={selectedCode}
                    onChange={(e) => {
                      const found = state.products.find(
                        (p) => p.productCode === e.target.value
                      );
                      if (found) loadProductIntoEditor(found);
                    }}
                    className="w-full max-w-full rounded-md border border-[#ced4da] bg-[#f8f9fa] px-3 py-1.5 font-mono text-xs font-medium text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none sm:w-auto"
                  >
                    {state.products.map((p) => (
                      <option key={p.productCode} value={p.productCode}>
                        {p.productCode} — {p.displayName} (v{p.version})
                      </option>
                    ))}
                  </select>
                </div>

                <button
                  type="button"
                  onClick={handleLoadRevisions}
                  disabled={isPending || !selectedProduct}
                  className="inline-flex items-center gap-1.5 rounded-md border border-[#ced4da] bg-white px-3 py-1.5 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9] disabled:opacity-50"
                >
                  <History className="h-3.5 w-3.5" />
                  Revision History
                </button>
              </div>

              {/* Revision History Drawer (placed immediately below selector so it is visible without scrolling) */}
              {showRevisions && (
                <div className="o_form_sheet">
                  <div className="flex items-center justify-between border-b border-[#dee2e6] pb-3">
                    <h3 className="text-xs font-semibold text-[#0f172a]">
                      Immutable Revisions — {selectedCode} ({revisions.length})
                    </h3>
                    <button
                      type="button"
                      onClick={() => setShowRevisions(false)}
                      className="text-xs font-medium text-[#0a5c56] hover:underline"
                    >
                      Close
                    </button>
                  </div>
                  <div className="mt-2 divide-y divide-[#dee2e6]">
                    {revisions.map((rev) => (
                      <div
                        key={rev.revisionId}
                        className="flex flex-wrap items-center justify-between gap-2 py-2.5 text-xs hover:bg-[#f1f5f9]"
                      >
                        <div>
                          <div className="flex flex-wrap items-center gap-2">
                            <span className="mizan-tabular font-mono font-semibold text-[#0f172a]">
                              v{rev.version}
                            </span>
                            <span className="font-mono text-[11px] text-[#334155]">
                              {rev.snapshot.accountingRegime}
                            </span>
                            <StatusBadge status={rev.snapshot.status} />
                          </div>
                          <p className="mt-0.5 text-xs text-[#334155]">
                            {rev.changeReason}
                          </p>
                        </div>
                        <div className="mizan-tabular font-mono text-[11px] text-[#64748b]">
                          {rev.changedByUserId} ·{" "}
                          {rev.recordedAtUtc.slice(0, 19).replace("T", " ")}
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {selectedProduct && (
                <form onSubmit={handleSaveMapping} className="space-y-5">
                  {/* Product Metadata & Shariah Regime Card */}
                  <div className="o_form_sheet">
                    <h2 className="text-sm font-semibold text-[#0f172a]">
                      Product Configuration &amp; Accounting Regime
                    </h2>
                    <p className="mt-0.5 text-xs text-[#334155]">
                      Updates execute atomically through{" "}
                      <span className="font-mono">PRODUCT_MAPPING:UPSERT</span>{" "}
                      with optimistic version locking (v
                      {selectedProduct.version}) and immutable revision
                      snapshots.
                    </p>

                    <div className="mt-4 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
                      <div className="sm:col-span-2">
                        <label
                          htmlFor="edit-display-name"
                          className="block text-xs font-medium text-[#334155]"
                        >
                          Display Name
                        </label>
                        <input
                          id="edit-display-name"
                          type="text"
                          value={editDisplayName}
                          onChange={(e) => setEditDisplayName(e.target.value)}
                          className="mt-1 w-full rounded-md border border-[#ced4da] px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                        />
                      </div>

                      <div>
                        <label
                          htmlFor="edit-accounting-regime"
                          className="block text-xs font-medium text-[#334155]"
                        >
                          Accounting Rule (Regime)
                        </label>
                        <select
                          id="edit-accounting-regime"
                          value={editRegime}
                          onChange={(e) =>
                            setEditRegime(e.target.value as AccountingRegimeDto)
                          }
                          className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                        >
                          <option value="CASH_BASED">CASH_BASED</option>
                          <option value="ACCRUAL_PERIODIC">
                            ACCRUAL_PERIODIC
                          </option>
                          <option value="ACCRUAL_UPFRONT">
                            ACCRUAL_UPFRONT
                          </option>
                        </select>
                      </div>

                      <div>
                        <label
                          htmlFor="edit-lifecycle-status"
                          className="block text-xs font-medium text-[#334155]"
                        >
                          Lifecycle Status
                        </label>
                        <select
                          id="edit-lifecycle-status"
                          value={editStatus}
                          onChange={(e) =>
                            setEditStatus(
                              e.target.value as ProductLifecycleStatusDto
                            )
                          }
                          className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                        >
                          <option value="DRAFT">DRAFT</option>
                          <option value="ACTIVE">ACTIVE</option>
                          <option value="DEPRECATED">DEPRECATED</option>
                          <option value="ARCHIVED">ARCHIVED</option>
                        </select>
                      </div>
                    </div>

                    {selectedProduct.domainType === "MURABAHA" &&
                      editRegime === "ACCRUAL_UPFRONT" &&
                      !state.allowNeutralComparisonMode && (
                        <div className="mt-3 flex items-center gap-2 rounded-md border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-900">
                          <ShieldAlert className="h-4 w-4 shrink-0 text-amber-700" />
                          <span>
                            Shariah Guard Active: Submitting{" "}
                            <span className="font-mono font-semibold">
                              ACCRUAL_UPFRONT
                            </span>{" "}
                            on Murabaha while{" "}
                            <span className="font-mono">
                              allowNeutralComparisonMode=false
                            </span>{" "}
                            will be rejected server-side with{" "}
                            <span className="font-mono font-semibold">
                              MURABAHA_UPFRONT_ACCRUAL_FORBIDDEN
                            </span>
                            .
                          </span>
                        </div>
                      )}

                    <div className="mt-4">
                      <label
                        htmlFor="edit-change-reason"
                        className="block text-xs font-medium text-[#334155]"
                      >
                        Change Reason (Audit Trail)
                      </label>
                      <input
                        id="edit-change-reason"
                        type="text"
                        value={editChangeReason}
                        onChange={(e) => setEditChangeReason(e.target.value)}
                        className="mt-1 w-full rounded-md border border-[#ced4da] px-3 py-2 text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                      />
                    </div>
                  </div>

                  {/* Base Role-to-GL Bindings Table */}
                  <div className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white">
                    <div className="border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
                      <h3 className="text-xs font-semibold text-[#0f172a]">
                        Base Role-to-GL Bindings ({editorRolesList.length} Roles)
                      </h3>
                    </div>
                    <div className="max-h-[540px] overflow-auto">
                      <table className="w-full min-w-[640px] border-collapse text-left text-xs">
                        <thead className="sticky top-0 z-10 border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wide text-[#334155]">
                          <tr className="h-[40px]">
                            <th className="px-4 py-0">Logical Role</th>
                            <th className="px-4 py-0">Expected Class</th>
                            <th className="px-4 py-0">Mapped GL Account</th>
                            <th className="px-4 py-0">GL Metadata</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-[#dee2e6]">
                          {editorRolesList.map((roleName) => {
                            const glCode = editRoleBindings[roleName] ?? "";
                            const glInfo = glByCode.get(glCode);
                            return (
                              <tr
                                key={roleName}
                                className="h-[40px] transition-colors hover:bg-[#f1f5f9]"
                              >
                                <td className="px-4 py-1.5 font-mono font-semibold text-[#0f172a]">
                                  {roleName}
                                </td>
                                <td className="px-4 py-1.5 font-mono text-[11px] text-[#334155]">
                                  {ROLE_EXPECTED_CLASS[roleName] ?? "DETAIL"}
                                </td>
                                <td className="px-4 py-1.5">
                                  <select
                                    aria-label={`GL mapping for ${roleName}`}
                                    value={glCode}
                                    onChange={(e) =>
                                      setEditRoleBindings((prev) => ({
                                        ...prev,
                                        [roleName]: e.target.value,
                                      }))
                                    }
                                    className="w-full max-w-xs rounded-md border border-[#ced4da] bg-white px-2.5 py-1 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                                  >
                                    <option value="">— Unbound —</option>
                                    {state.glAccounts.map((g) => (
                                      <option key={g.glCode} value={g.glCode}>
                                        {g.glCode} · {g.name} [
                                        {g.usage === "HEADER"
                                          ? "HEADER"
                                          : g.classification}
                                        {g.disabled ? " · DISABLED" : ""}]
                                      </option>
                                    ))}
                                  </select>
                                </td>
                                <td className="px-4 py-1.5 font-mono text-[11px] text-[#334155]">
                                  {glInfo ? (
                                    <div className="flex flex-wrap items-center gap-1.5">
                                      <span>
                                        {glInfo.usage} · {glInfo.normalSide}
                                      </span>
                                      {glInfo.allowedAssets.map((a) => (
                                        <AssetUnitBadge
                                          key={a}
                                          assetCode={a}
                                        />
                                      ))}
                                    </div>
                                  ) : (
                                    <span className="text-[#64748b]">
                                      Not bound
                                    </span>
                                  )}
                                </td>
                              </tr>
                            );
                          })}
                        </tbody>
                      </table>
                    </div>
                  </div>

                  {/* Payment Channel & Charge Overrides */}
                  <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
                    <div className="o_form_sheet">
                      <h3 className="text-xs font-semibold text-[#0f172a]">
                        Tier 2 · Payment Channel Overrides
                      </h3>
                      <p className="mt-0.5 text-[11px] text-[#334155]">
                        Overrides FUND_SOURCE / cash roles by settlement rail
                        (DEPOSIT_AUTO targets Liability 2110).
                      </p>
                      <div className="mt-3 space-y-2.5">
                        {PAYMENT_CHANNELS.map((ch) => (
                          <div
                            key={ch}
                            className="flex flex-col gap-1 sm:flex-row sm:items-center sm:justify-between"
                          >
                            <label
                              htmlFor={`pay-override-${ch}`}
                              className="font-mono text-xs font-medium text-[#0f172a]"
                            >
                              {ch}
                            </label>
                            <select
                              id={`pay-override-${ch}`}
                              value={editPaymentOverrides[ch] ?? ""}
                              onChange={(e) =>
                                setEditPaymentOverrides((prev) => ({
                                  ...prev,
                                  [ch]: e.target.value,
                                }))
                              }
                              className="w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-1.5 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none sm:w-64"
                            >
                              <option value="">— Use Base Role —</option>
                              {state.glAccounts.map((g) => (
                                <option key={g.glCode} value={g.glCode}>
                                  {g.glCode} · {g.name} ({g.usage})
                                </option>
                              ))}
                            </select>
                          </div>
                        ))}
                      </div>
                    </div>

                    <div className="o_form_sheet">
                      <h3 className="text-xs font-semibold text-[#0f172a]">
                        Tier 1 · Charge Overrides (Highest Precedence)
                      </h3>
                      <p className="mt-0.5 text-[11px] text-[#334155]">
                        Takes top precedence over payment channels &amp; base
                        roles. TAZIR is Shariah-locked to Liability 2410/2420.
                      </p>
                      <div className="mt-3 space-y-2.5">
                        {CHARGE_CODES.map((cc) => (
                          <div
                            key={cc}
                            className="flex flex-col gap-1 sm:flex-row sm:items-center sm:justify-between"
                          >
                            <label
                              htmlFor={`chg-override-${cc}`}
                              className="font-mono text-xs font-medium text-[#0f172a]"
                            >
                              {cc}
                            </label>
                            <select
                              id={`chg-override-${cc}`}
                              value={editChargeOverrides[cc] ?? ""}
                              onChange={(e) =>
                                setEditChargeOverrides((prev) => ({
                                  ...prev,
                                  [cc]: e.target.value,
                                }))
                              }
                              className="w-full rounded-md border border-[#ced4da] bg-white px-2.5 py-1.5 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none sm:w-64"
                            >
                              <option value="">— No Override —</option>
                              {state.glAccounts.map((g) => (
                                <option key={g.glCode} value={g.glCode}>
                                  {g.glCode} · {g.name} ({g.usage})
                                </option>
                              ))}
                            </select>
                          </div>
                        ))}
                      </div>
                    </div>
                  </div>

                  {/* Save Bar */}
                  <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[#dee2e6] bg-white px-5 py-3.5">
                    <div className="font-mono text-xs text-[#334155]">
                      Command:{" "}
                      <span className="font-semibold text-[#0f172a]">
                        PRODUCT_MAPPING:UPSERT
                      </span>{" "}
                      · Optimistic Lock v{selectedProduct.version}
                    </div>
                    <button
                      type="submit"
                      disabled={isPending}
                      className="inline-flex items-center gap-1.5 rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-medium text-white hover:bg-[#0a3629] disabled:opacity-50"
                    >
                      <Save className="h-3.5 w-3.5" />
                      Save Product Mapping
                    </button>
                  </div>
                </form>
              )}

            </>
          )}
        </div>
      )}

      {/* TAB 3: LIVE RESOLUTION SIMULATOR */}
      {activeTab === "SIMULATOR" && (
        <div className="grid grid-cols-1 gap-5 lg:grid-cols-12">
          {/* Left: Simulator Controls */}
          <div className="o_form_sheet space-y-4 lg:col-span-5">
            <div>
              <h2 className="text-sm font-semibold text-[#0f172a]">
                Live Precedence Resolution Simulator
              </h2>
              <p className="mt-0.5 text-xs text-[#334155]">
                Dry-run GL resolution against the live Chart of Accounts.
              </p>
            </div>

            {/* Quick Presets */}
            <div className="space-y-1.5">
              <div className="text-[11px] font-medium text-[#334155]">
                Quick Test Scenarios
              </div>
              <div className="flex flex-wrap gap-1.5">
                <button
                  type="button"
                  onClick={() =>
                    runSimulation({
                      productCode: "MRB-RETAIL-01",
                      role: "CHARITY_TAZIR_POOL",
                      paymentType: "DEPOSIT_AUTO",
                      chargeCode: "TAZIR",
                      assetCode: "",
                      executionPath: "TRANSACTION",
                    })
                  }
                  disabled={isPending}
                  className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-2.5 py-1 font-mono text-[11px] text-[#0f172a] hover:bg-[#f1f5f9]"
                >
                  MRB + TAZIR → 2410
                </button>
                <button
                  type="button"
                  onClick={() =>
                    runSimulation({
                      productCode: "MRB-RETAIL-01",
                      role: "FUND_SOURCE",
                      paymentType: "DEPOSIT_AUTO",
                      chargeCode: "",
                      assetCode: "",
                      executionPath: "TRANSACTION",
                    })
                  }
                  disabled={isPending}
                  className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-2.5 py-1 font-mono text-[11px] text-[#0f172a] hover:bg-[#f1f5f9]"
                >
                  MRB + DEPOSIT_AUTO → 2110
                </button>
                <button
                  type="button"
                  onClick={() =>
                    runSimulation({
                      productCode: "PROC-STD",
                      role: "FUND_SOURCE",
                      paymentType: "WIRE",
                      chargeCode: "",
                      assetCode: "",
                      executionPath: "STANDALONE",
                    })
                  }
                  disabled={isPending}
                  className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-2.5 py-1 font-mono text-[11px] text-[#0f172a] hover:bg-[#f1f5f9]"
                >
                  PROC-STD + WIRE → 1140
                </button>
                <button
                  type="button"
                  onClick={() =>
                    runSimulation({
                      productCode: "GLD-CUST-01",
                      role: "VAULT_BULLION",
                      paymentType: "",
                      chargeCode: "",
                      assetCode: "GOLD_G",
                      executionPath: "STANDALONE",
                    })
                  }
                  disabled={isPending}
                  className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-2.5 py-1 font-mono text-[11px] text-[#0f172a] hover:bg-[#f1f5f9]"
                >
                  GLD-CUST-01 + GOLD_G → 1110
                </button>
              </div>
            </div>

            <div className="space-y-3 pt-1">
              <div>
                <label
                  htmlFor="sim-product"
                  className="block text-xs font-medium text-[#334155]"
                >
                  Product Code
                </label>
                <select
                  id="sim-product"
                  value={simProductCode}
                  onChange={(e) => {
                    const nextCode = e.target.value;
                    setSimProductCode(nextCode);
                    const found = state.products.find(
                      (p) => p.productCode === nextCode
                    );
                    if (found) {
                      const roles = Object.keys(found.roleBindings);
                      if (!roles.includes(simRole) && roles[0]) {
                        setSimRole(roles[0]);
                      }
                    }
                  }}
                  className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                >
                  {state.products.map((p) => (
                    <option key={p.productCode} value={p.productCode}>
                      {p.productCode} ({p.domainType})
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label
                  htmlFor="sim-role"
                  className="block text-xs font-medium text-[#334155]"
                >
                  Logical Role
                </label>
                <select
                  id="sim-role"
                  value={simRole}
                  onChange={(e) => setSimRole(e.target.value)}
                  className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                >
                  {simulatorRoleOptions.map((r) => (
                    <option key={r} value={r}>
                      {r}
                    </option>
                  ))}
                </select>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div>
                  <label
                    htmlFor="sim-payment-type"
                    className="block text-xs font-medium text-[#334155]"
                  >
                    Payment Type (Tier 2)
                  </label>
                  <select
                    id="sim-payment-type"
                    value={simPaymentType}
                    onChange={(e) =>
                      setSimPaymentType(
                        e.target.value as PaymentChannelCodeDto | ""
                      )
                    }
                    className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="">None</option>
                    {PAYMENT_CHANNELS.map((ch) => (
                      <option key={ch} value={ch}>
                        {ch}
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label
                    htmlFor="sim-charge-code"
                    className="block text-xs font-medium text-[#334155]"
                  >
                    Charge Code (Tier 1)
                  </label>
                  <select
                    id="sim-charge-code"
                    value={simChargeCode}
                    onChange={(e) =>
                      setSimChargeCode(
                        e.target.value as ChargeOverrideCodeDto | ""
                      )
                    }
                    className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="">None</option>
                    {CHARGE_CODES.map((cc) => (
                      <option key={cc} value={cc}>
                        {cc}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div>
                  <label
                    htmlFor="sim-asset"
                    className="block text-xs font-medium text-[#334155]"
                  >
                    Asset Override
                  </label>
                  <select
                    id="sim-asset"
                    value={simAssetCode}
                    onChange={(e) =>
                      setSimAssetCode(e.target.value as AssetCode | "")
                    }
                    className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="">Product / Role Default</option>
                    <option value="USD">USD</option>
                    <option value="GOLD_G">GOLD_G</option>
                    <option value="SPEC_UNIT">SPEC_UNIT</option>
                  </select>
                </div>

                <div>
                  <label
                    htmlFor="sim-path"
                    className="block text-xs font-medium text-[#334155]"
                  >
                    Execution Path
                  </label>
                  <select
                    id="sim-path"
                    value={simPath}
                    onChange={(e) =>
                      setSimPath(e.target.value as "TRANSACTION" | "STANDALONE")
                    }
                    className="mt-1 w-full rounded-md border border-[#ced4da] bg-white px-3 py-2 font-mono text-xs text-[#0f172a] focus:border-[#0f4c3a] focus:outline-none"
                  >
                    <option value="TRANSACTION">Firestore Transaction</option>
                    <option value="STANDALONE">Standalone Read</option>
                  </select>
                </div>
              </div>

              <button
                type="button"
                onClick={() => runSimulation()}
                disabled={isPending || state.products.length === 0}
                className="inline-flex w-full items-center justify-center gap-1.5 rounded-md bg-[#0f4c3a] px-4 py-2.5 text-xs font-medium text-white hover:bg-[#0a3629] disabled:opacity-50"
              >
                <Play className="h-3.5 w-3.5" />
                Run Live GL Resolution
              </button>
            </div>
          </div>

          {/* Right: Resolution Trace & Output */}
          <div className="o_form_sheet space-y-4 lg:col-span-7">
            <h3 className="text-sm font-semibold text-[#0f172a]">
              3-Tier Precedence Trace &amp; Resolved Target GL
            </h3>

            {/* 3-Tier Visual Hierarchy */}
            <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
              {(
                [
                  {
                    tier: "CHARGE_OVERRIDE",
                    label: "Tier 1 · Charge Override",
                    desc: "TAZIR / TAWIDH / Fees",
                  },
                  {
                    tier: "PAYMENT_TYPE_OVERRIDE",
                    label: "Tier 2 · Payment Channel",
                    desc: "WIRE / DEPOSIT_AUTO / TELLER",
                  },
                  {
                    tier: "BASE_ROLE",
                    label: "Tier 3 · Base Role",
                    desc: "Default roleBindings[role]",
                  },
                ] as const
              ).map((step) => {
                const isWinner =
                  simResult?.resolved.resolutionSource === step.tier;
                return (
                  <div
                    key={step.tier}
                    className={`rounded-lg border p-3 transition-colors ${
                      isWinner
                        ? "border-[#0f4c3a] bg-[#e6f0ec]"
                        : "border-[#dee2e6] bg-[#f8f9fa]"
                    }`}
                  >
                    <div
                      className={`font-mono text-[11px] font-semibold ${
                        isWinner ? "text-[#0f4c3a]" : "text-[#334155]"
                      }`}
                    >
                      {step.label}
                    </div>
                    <div className="mt-0.5 text-[11px] text-[#64748b]">
                      {step.desc}
                    </div>
                  </div>
                );
              })}
            </div>

            {simError && (
              <div
                role="alert"
                className="rounded-lg border border-rose-200 bg-rose-50 p-4 text-xs text-rose-900"
              >
                <div className="font-mono font-semibold">
                  [{simError.code ?? "RESOLUTION_ERROR"}]
                </div>
                <p className="mt-1">{simError.message}</p>
              </div>
            )}

            {simResult ? (
              <div className="space-y-4 rounded-lg border border-[#0f4c3a]/25 bg-[#e6f0ec]/40 p-5">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <CheckCircle2 className="h-5 w-5 text-[#0f4c3a]" />
                    <span className="mizan-tabular font-mono text-lg font-bold text-[#0f172a]">
                      {simResult.resolved.glCode}
                    </span>
                    <ArrowRight className="h-4 w-4 text-[#64748b]" />
                    <span className="text-sm font-semibold text-[#0f172a]">
                      {simResult.resolved.glName}
                    </span>
                  </div>
                  <StatusBadge
                    status={simResult.resolved.resolutionSource}
                    tone="success"
                    label={simResult.resolved.resolutionSource}
                  />
                </div>

                <div className="grid grid-cols-2 gap-x-5 gap-y-3 border-t border-[#0f4c3a]/20 pt-3 text-xs sm:grid-cols-3">
                  <div className="min-w-0">
                    <div className="text-[11px] text-[#64748b]">
                      Resolved From Key
                    </div>
                    <div className="mt-0.5 break-all font-mono font-medium text-[#0f172a]">
                      {simResult.resolved.resolvedFromKey}
                    </div>
                  </div>
                  <div>
                    <div className="text-[11px] text-[#64748b]">
                      Classification
                    </div>
                    <div className="mt-0.5 font-mono font-medium text-[#0f172a]">
                      {simResult.resolved.classification} (
                      {simResult.resolved.normalBalance})
                    </div>
                  </div>
                  <div>
                    <div className="text-[11px] text-[#64748b]">
                      Accounting Rule
                    </div>
                    <div className="mt-0.5 font-mono font-medium text-[#0f172a]">
                      {simResult.accountingRegime}
                    </div>
                  </div>
                  <div>
                    <div className="text-[11px] text-[#64748b]">
                      Product Version
                    </div>
                    <div className="mizan-tabular mt-0.5 font-mono font-medium text-[#0f172a]">
                      {simResult.resolved.productCode} · v
                      {simResult.resolved.productVersion}
                    </div>
                  </div>
                  <div>
                    <div className="text-[11px] text-[#64748b]">
                      Execution Mode
                    </div>
                    <div className="mt-0.5 font-mono font-medium text-[#0f172a]">
                      {simResult.executionPath}
                    </div>
                  </div>
                </div>
              </div>
            ) : (
              !simError && (
                <div className="rounded-lg border border-dashed border-[#ced4da] bg-[#f8f9fa] px-6 py-10 text-center text-xs text-[#334155]">
                  Select a preset or choose product, role, payment type, and
                  charge code, then click{" "}
                  <strong className="text-[#0f172a]">
                    Run Live GL Resolution
                  </strong>
                  .
                </div>
              )
            )}
          </div>
        </div>
      )}
      </div>
    </div>
  );
}
