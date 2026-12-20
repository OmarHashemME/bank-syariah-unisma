"use client";

import { useMemo, useRef, useState, useTransition } from "react";
import { motion } from "motion/react";
import {
  AlertTriangle,
  ArrowRight,
  ArrowRightLeft,
  Banknote,
  Boxes,
  CheckCircle2,
  ClipboardCheck,
  LayoutDashboard,
  PackageCheck,
  Plus,
  RefreshCw,
  Store,
  Warehouse,
} from "lucide-react";
import { formatMinor, mulDivRoundHalfUp, parseMinor } from "@/lib/money";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  StatusBarChevron,
  type StatusStage,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import {
  approvePurchaseOrderAction,
  cancelPurchaseOrderAction,
  createPurchaseOrderAction,
  getProcurementWorkbenchDataAction,
  receiveGoodsAction,
  settleSupplierAction,
} from "./actions";

export interface PurchaseOrderDto {
  poId: string;
  officeId: string;
  productCode: "PROC-STD";
  supplierPartyId: string;
  sku: string;
  batchId: string;
  itemName: string;
  warehouseId: string;
  orderedQtyMinor: string;
  receivedQtyMinor: string;
  rejectedQtyMinor: string;
  unitCostMinor: string;
  orderedTotalCostMinor: string;
  receivedTotalCostMinor: string;
  settledAmountMinor: string;
  status:
    | "DRAFT"
    | "PENDING_APPROVAL"
    | "APPROVED"
    | "PARTIALLY_RECEIVED"
    | "RECEIVED"
    | "SETTLED"
    | "REJECTED"
    | "CANCELLED";
  grnIds: string[];
  settlementIds: string[];
  createdByUserId: string;
  approvedByUserId: string | null;
  approvedAtUtc: string | null;
  cancelOrRejectReason: string | null;
  createdAtUtc: string;
  updatedAtUtc: string;
  version: number;
}

export interface GoodsReceiptNoteDto {
  grnId: string;
  poId: string;
  officeId: string;
  warehouseId: string;
  lotId: string;
  sku: string;
  batchId: string;
  acceptedQtyMinor: string;
  rejectedQtyMinor: string;
  rejectionReason: string | null;
  receiptCostMinor: string;
  journalId: string | null;
  reversed: boolean;
  reversalJournalId: string | null;
  receivedByUserId: string;
  receivedAtUtc: string;
}

export interface SupplierSettlementDto {
  settlementId: string;
  poId: string;
  officeId: string;
  supplierPartyId: string;
  paymentType: "CASH_VAULT" | "WIRE";
  amountMinor: string;
  journalId: string;
  reversed: boolean;
  reversalJournalId: string | null;
  settledByUserId: string;
  settledAtUtc: string;
}

export interface InventoryLotDto {
  lotId: string;
  officeId: string;
  warehouseId: string;
  sku: string;
  batchId: string;
  itemName: string;
  sourceType: "PROCUREMENT" | "SALAM_DELIVERY";
  sourceGlRole: "INVENTORY_ASSET" | "SALAM_INVENTORY";
  ownedQtyMinor: string;
  reservedQtyMinor: string;
  totalCostMinor: string;
  weightedAvgUnitCostMinor: string;
  status: "AVAILABLE" | "DEPLETED" | "QUARANTINED";
  createdAtUtc: string;
  updatedAtUtc: string;
  version: number;
}

export interface VerifiedSupplierOptionDto {
  partyId: string;
  legalName: string;
  officeId: string;
  tradeLicenseRef: string;
  categories: string[];
}

export interface ControlBalancesDto {
  inventoryGlCode: string;
  inventoryBalanceMinor: string;
  gitGlCode: string;
  gitBalanceMinor: string;
  payableGlCode: string;
  payableBalanceMinor: string;
  wireGlCode: string;
  wireBalanceMinor: string;
  vaultGlCode: string;
  vaultBalanceMinor: string;
}

export interface ProcurementWorkbenchState {
  tenantId: string;
  epochId: string;
  officeId: string;
  actorId: string;
  role: string;
  businessDate: string;
  dayStatus: string;
  purchaseOrders: PurchaseOrderDto[];
  grns: GoodsReceiptNoteDto[];
  settlements: SupplierSettlementDto[];
  lots: InventoryLotDto[];
  verifiedSuppliers: VerifiedSupplierOptionDto[];
  controlBalances: ControlBalancesDto;
}

interface Props {
  initialData: ProcurementWorkbenchState;
  initialError: string | null;
}

type ActiveTab = "overview" | "pos" | "grn" | "lots";

interface FeedbackBanner {
  tone: "success" | "warning" | "error";
  code?: string;
  message: string;
}

function formatUsd(minorStr: string): string {
  return formatMinor(BigInt(minorStr || "0"), "USD");
}

function formatQty(minorStr: string): string {
  return formatMinor(BigInt(minorStr || "0"), "SPEC_UNIT");
}

function buildPoStages(status: PurchaseOrderDto["status"]): StatusStage[] {
  if (status === "REJECTED" || status === "CANCELLED") {
    return [
      { id: "DRAFT", label: "Draft", state: "completed" },
      { id: "PENDING_APPROVAL", label: "Pending Approval", state: "completed" },
      { id: status, label: status === "REJECTED" ? "Rejected" : "Cancelled", state: "danger" },
    ];
  }
  const order: PurchaseOrderDto["status"][] = [
    "DRAFT",
    "PENDING_APPROVAL",
    "APPROVED",
    "RECEIVED",
    "SETTLED",
  ];
  const labels: Record<string, string> = {
    DRAFT: "Draft",
    PENDING_APPROVAL: "Pending",
    APPROVED: "Approved",
    RECEIVED: status === "PARTIALLY_RECEIVED" ? "Part. Received" : "Received",
    SETTLED: "Settled",
  };
  const activeKey = status === "PARTIALLY_RECEIVED" ? "RECEIVED" : status;
  const activeIdx = order.indexOf(activeKey);
  return order.map((id, idx) => ({
    id,
    label: labels[id],
    state: idx < activeIdx ? "completed" : idx === activeIdx ? "active" : "upcoming",
  }));
}

export function ProcurementWorkbench({ initialData, initialError }: Props) {
  const [data, setData] = useState<ProcurementWorkbenchState>(initialData);
  const [activeTab, setActiveTab] = useState<ActiveTab>("overview");
  useSyncAppSubMenu(activeTab, setActiveTab);
  const [feedback, setFeedback] = useState<FeedbackBanner | null>(
    initialError ? { tone: "error", message: initialError } : null
  );
  const inFlightRef = useRef(false);
  const [isPending, startTransition] = useTransition();

  // Create PO Form
  const [poIdInput, setPoIdInput] = useState("");
  const [supplierInput, setSupplierInput] = useState(
    initialData.verifiedSuppliers[0]?.partyId ?? "SUP-001"
  );
  const [skuInput, setSkuInput] = useState("LAPTOP-PRO-16");
  const [batchInput, setBatchInput] = useState("BATCH-2026-A");
  const [itemNameInput, setItemNameInput] = useState(
    "Commercial Workstation Laptop 16-inch"
  );
  const [warehouseInput, setWarehouseInput] = useState("WH-MAIN-01");
  const [orderedQtyInput, setOrderedQtyInput] = useState("10.000");
  const [unitCostInput, setUnitCostInput] = useState("500.00");
  const [submitImmediately, setSubmitImmediately] = useState(true);

  // Selected PO for lifecycle & settlement
  const [selectedPoId, setSelectedPoId] = useState<string>(
    initialData.purchaseOrders[0]?.poId ?? ""
  );
  const [decisionReason, setDecisionReason] = useState(
    "Supplier pricing & stock availability confirmed"
  );

  // Settlement Form
  const [settleAmountInput, setSettleAmountInput] = useState("5000.00");
  const [settleChannelInput, setSettleChannelInput] = useState<
    "WIRE" | "CASH_VAULT"
  >("WIRE");

  // GRN Form
  const [grnPoId, setGrnPoId] = useState<string>(
    initialData.purchaseOrders.find(
      (p) => p.status === "APPROVED" || p.status === "PARTIALLY_RECEIVED"
    )?.poId ?? ""
  );
  const [grnAcceptedInput, setGrnAcceptedInput] = useState("6.000");
  const [grnRejectedInput, setGrnRejectedInput] = useState("0.000");
  const [grnRejectionReason, setGrnRejectionReason] = useState("");

  const effectiveSelectedPoId = useMemo(() => {
    if (data.purchaseOrders.some((p) => p.poId === selectedPoId)) {
      return selectedPoId;
    }
    return data.purchaseOrders[0]?.poId ?? "";
  }, [data.purchaseOrders, selectedPoId]);

  const selectedPo = useMemo(
    () =>
      data.purchaseOrders.find((p) => p.poId === effectiveSelectedPoId) ?? null,
    [data.purchaseOrders, effectiveSelectedPoId]
  );

  const receivablePos = useMemo(
    () =>
      data.purchaseOrders.filter(
        (p) => p.status === "APPROVED" || p.status === "PARTIALLY_RECEIVED"
      ),
    [data.purchaseOrders]
  );

  const effectiveGrnPoId = useMemo(() => {
    if (receivablePos.some((p) => p.poId === grnPoId)) {
      return grnPoId;
    }
    return receivablePos[0]?.poId ?? "";
  }, [receivablePos, grnPoId]);

  const selectedGrnPo = useMemo(
    () => receivablePos.find((p) => p.poId === effectiveGrnPoId) ?? null,
    [receivablePos, effectiveGrnPoId]
  );

  const previewOrderTotalUsd = useMemo(() => {
    try {
      const qtyMinor = parseMinor(orderedQtyInput, "SPEC_UNIT");
      const unitMinor = parseMinor(unitCostInput, "USD");
      if (qtyMinor <= 0n || unitMinor <= 0n) return "—";
      const totalMinor = mulDivRoundHalfUp(qtyMinor, unitMinor, 1000n);
      return formatMinor(totalMinor, "USD");
    } catch {
      return "—";
    }
  }, [orderedQtyInput, unitCostInput]);

  async function refreshData(selectPo?: string) {
    try {
      const res = await getProcurementWorkbenchDataAction();
      if (res.ok) {
        const next = res.data as unknown as ProcurementWorkbenchState;
        setData(next);
        if (selectPo) {
          setSelectedPoId(selectPo);
          const found = next.purchaseOrders.find((p) => p.poId === selectPo);
          if (
            found &&
            (found.status === "APPROVED" || found.status === "PARTIALLY_RECEIVED")
          ) {
            setGrnPoId(selectPo);
          }
        }
        if (
          next.verifiedSuppliers.length > 0 &&
          !next.verifiedSuppliers.some((s) => s.partyId === supplierInput)
        ) {
          setSupplierInput(next.verifiedSuppliers[0].partyId);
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
            ? `Network/server error while refreshing procurement data: ${err.message}`
            : "Network/server error — refresh before retrying to avoid duplicate submission.",
      });
    }
  }

  function handleCreatePo(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await createPurchaseOrderAction({
          poId: poIdInput.trim() || undefined,
          supplierPartyId: supplierInput,
          sku: skuInput,
          batchId: batchInput,
          itemName: itemNameInput,
          warehouseId: warehouseInput,
          orderedQtyUnits: orderedQtyInput,
          unitCostUsd: unitCostInput,
          submitForApproval: submitImmediately,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}). Switch to Checker in Governance & COB to approve.`,
            });
            return;
          }
          const createdId = res.data.po?.poId;
          await refreshData(createdId);
          setFeedback({
            tone: "success",
            message: `Purchase Order ${createdId ?? ""} created (${res.data.po?.status ?? ""}) for ${formatQty(res.data.po?.orderedQtyMinor ?? "0")} totaling ${formatUsd(res.data.po?.orderedTotalCostMinor ?? "0")}.`,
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

  function handleApproveDecision(
    po: PurchaseOrderDto,
    decision: "SUBMIT" | "APPROVE" | "REJECT"
  ) {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await approvePurchaseOrderAction({
          poId: po.poId,
          decision,
          reason: decisionReason,
          expectedVersion: po.version,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}). Switch to Checker in Governance & COB to approve.`,
            });
            return;
          }
          await refreshData(po.poId);
          setFeedback({
            tone: "success",
            message: `PO ${po.poId} transitioned ${po.status} → ${res.data.po?.status ?? decision} (cmd ${res.data.commandId}).`,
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

  function handleCancelPo(po: PurchaseOrderDto) {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await cancelPurchaseOrderAction({
          poId: po.poId,
          reason: decisionReason || "Cancelled by procurement officer",
          expectedVersion: po.version,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}). Switch to Checker in Governance & COB to approve.`,
            });
            return;
          }
          await refreshData(po.poId);
          setFeedback({
            tone: "success",
            message: `PO ${po.poId} cancelled cleanly (zero receipts/settlements).`,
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

  function handleReceiveGoods(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedGrnPo || inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await receiveGoodsAction({
          poId: selectedGrnPo.poId,
          acceptedQtyUnits: grnAcceptedInput,
          rejectedQtyUnits: grnRejectedInput,
          rejectionReason: grnRejectionReason,
          expectedPoVersion: selectedGrnPo.version,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}). Switch to Checker in Governance & COB to approve.`,
            });
            return;
          }
          await refreshData(selectedGrnPo.poId);
          const grn = res.data.grn;
          const jeMsg = res.data.journalId
            ? `4-leg GRN Journal ${res.data.journalId} posted (${formatUsd(grn?.receiptCostMinor ?? "0")})`
            : "Inspection rejection logged (zero ledger impact)";
          setFeedback({
            tone: "success",
            message: `GRN ${grn?.grnId ?? ""} recorded on ${selectedGrnPo.poId}: accepted ${formatQty(grn?.acceptedQtyMinor ?? "0")}, rejected ${formatQty(grn?.rejectedQtyMinor ?? "0")}. ${jeMsg}.`,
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

  function handleSettleSupplier(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedPo || inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await settleSupplierAction({
          poId: selectedPo.poId,
          amountUsd: settleAmountInput,
          paymentType: settleChannelInput,
          expectedPoVersion: selectedPo.version,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedPo.poId);
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}, >= $10,000.00 threshold).`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `Settled ${formatUsd(res.data.settlement?.amountMinor ?? "0")} on ${selectedPo.poId} via ${settleChannelInput} (Journal ${res.data.journalId ?? ""}). PO status: ${res.data.po?.status ?? ""}.`,
            });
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
              ? `Network/server error — refresh before retrying to avoid duplicate submission. (${err.message})`
              : "Network/server error — refresh before retrying to avoid duplicate submission.",
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  const remainingPayableMinor = selectedPo
    ? BigInt(selectedPo.receivedTotalCostMinor) -
      BigInt(selectedPo.settledAmountMinor)
    : 0n;

  return (
    <motion.div
      initial={{ opacity: 0, y: 6 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.2 }}
      className="min-h-screen bg-[#f8f9fa]"
    >
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          { label: "Procurement & BAST" },
          {
            label:
              activeTab === "overview"
                ? "Overview"
                : activeTab === "pos"
                  ? "Purchase Orders"
                  : activeTab === "grn"
                    ? "Goods Receipt"
                    : "Owned Lots",
          },
        ]}
        primaryActionLabel={
          activeTab === "pos" ? "Back to Overview" : "New Purchase Order"
        }
        onPrimaryAction={() =>
          setActiveTab(activeTab === "pos" ? "overview" : "pos")
        }
      />

      <div className="mx-auto max-w-[1440px] space-y-4 px-4 py-4 sm:px-6">
        {/* Feedback Banner */}
        {feedback && (
          <div
            role="alert"
            data-testid="procurement-feedback"
            className={`flex items-start gap-2.5 rounded-lg border px-4 py-2.5 text-xs ${
              feedback.tone === "success"
                ? "border-[#008818]/30 bg-[rgba(0,169,69,0.08)] text-[#0f172a]"
                : feedback.tone === "warning"
                  ? "border-[rgba(245,158,11,0.4)] bg-[rgba(245,158,11,0.1)] text-[#9a6b01]"
                  : "border-[rgba(239,68,68,0.35)] bg-[rgba(239,68,68,0.08)] text-[#d23f3a]"
            }`}
          >
            {feedback.tone === "success" ? (
              <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[#0f4c3a]" />
            ) : (
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
            )}
            <div className="min-w-0 flex-1 break-words">
              {feedback.code && (
                <span className="mr-2 font-mono text-[11px] font-bold uppercase">
                  [{feedback.code}]
                </span>
              )}
              <span>{feedback.message}</span>
            </div>
          </div>
        )}

        {/* Navigation Tabs (mobile/tablet only; desktop uses Odoo 19 top bar sub-menus) */}
        <div
          role="tablist"
          className="flex w-full flex-wrap border-b border-[#dee2e6] bg-white px-2 pt-1 rounded-t-lg lg:hidden"
        >
          <button
            id="tab-procurement-overview"
            role="tab"
            type="button"
            aria-selected={activeTab === "overview"}
            onClick={() => setActiveTab("overview")}
            className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-semibold transition ${
              activeTab === "overview"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <LayoutDashboard className="h-3.5 w-3.5" />
            <span>Overview</span>
          </button>

          <button
            id="tab-pos"
            role="tab"
            type="button"
            aria-selected={activeTab === "pos"}
            onClick={() => setActiveTab("pos")}
            className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-semibold transition ${
              activeTab === "pos"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <ClipboardCheck className="h-3.5 w-3.5" />
            <span>Purchase Orders ({data.purchaseOrders.length})</span>
          </button>

          <button
            id="tab-grn"
            role="tab"
            type="button"
            aria-selected={activeTab === "grn"}
            onClick={() => setActiveTab("grn")}
            className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-semibold transition ${
              activeTab === "grn"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <PackageCheck className="h-3.5 w-3.5" />
            <span>Goods Receipt &amp; Inspection ({data.grns.length})</span>
          </button>

          <button
            id="tab-lots"
            role="tab"
            type="button"
            aria-selected={activeTab === "lots"}
            onClick={() => setActiveTab("lots")}
            className={`inline-flex items-center gap-2 border-b-2 px-3.5 py-2.5 text-xs font-semibold transition ${
              activeTab === "lots"
                ? "border-[#0f4c3a] text-[#0f4c3a]"
                : "border-transparent text-[#334155] hover:text-[#0f172a]"
            }`}
          >
            <Warehouse className="h-3.5 w-3.5" />
            <span>Bank-Owned Inventory Lots ({data.lots.length})</span>
          </button>
        </div>

      {/* OVERVIEW LANDING TAB */}
      {activeTab === "overview" && (
        <div className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Inventory ({data.controlBalances.inventoryGlCode})</span>
                <Boxes className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div data-testid="gl-bal-1410" className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {formatUsd(data.controlBalances.inventoryBalanceMinor)}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 text-[11px] text-[#5b646c]">
                {data.lots.filter((l) => l.status === "AVAILABLE").length} active bank-owned lot(s)
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Goods-in-Transit ({data.controlBalances.gitGlCode})</span>
                <ArrowRightLeft className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div data-testid="gl-bal-1430" className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {formatUsd(data.controlBalances.gitBalanceMinor)}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 text-[11px] text-[#5b646c]">
                Net-zero 4-leg GRN clearing bridge
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Supplier Payable ({data.controlBalances.payableGlCode})</span>
                <ClipboardCheck className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div data-testid="gl-bal-2210" className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {formatUsd(data.controlBalances.payableBalanceMinor)}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 text-[11px] text-[#5b646c]">
                {data.purchaseOrders.length} total PO(s) · {data.grns.length} GRN(s)
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Correspondent Wire ({data.controlBalances.wireGlCode})</span>
                <Banknote className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div data-testid="gl-bal-1140" className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {formatUsd(data.controlBalances.wireBalanceMinor)}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 text-[11px] text-[#5b646c]">
                Vault ({data.controlBalances.vaultGlCode}):{" "}
                <span className="font-mono mizan-tabular">{formatUsd(data.controlBalances.vaultBalanceMinor)}</span>
              </div>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
              <div className="border-b border-[#e9ecef] pb-3">
                <h2 className="text-sm font-bold text-[#0f172a]">Qabd Procurement Pipeline</h2>
                <p className="text-xs text-[#5b646c]">
                  Bank ownership verification before Murabaha sale ({data.officeId})
                </p>
              </div>
              <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-4">
                <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                  <div className="text-[11px] text-[#5b646c]">Total POs</div>
                  <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                    {data.purchaseOrders.length}
                  </div>
                </div>
                <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                  <div className="text-[11px] text-[#5b646c]">Settled POs</div>
                  <div className="mt-0.5 font-mono text-lg font-bold text-[#0f4c3a] mizan-tabular">
                    {data.purchaseOrders.filter((p) => p.status === "SETTLED").length}
                  </div>
                </div>
                <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                  <div className="text-[11px] text-[#5b646c]">GRNs Recorded</div>
                  <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                    {data.grns.length}
                  </div>
                </div>
                <div className="rounded-md border border-[#b2dfdb] bg-[#e6f4f1] p-3">
                  <div className="text-[11px] text-[#0a5c56]">Available Lots</div>
                  <div className="mt-0.5 font-mono text-lg font-bold text-[#0f4c3a] mizan-tabular">
                    {data.lots.filter((l) => l.status === "AVAILABLE").length}
                  </div>
                </div>
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
              <div className="border-b border-[#e9ecef] pb-3">
                <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                <p className="text-xs text-[#5b646c]">Move directly into PO, BAST receipt, or stock lots</p>
              </div>
              <div className="mt-3 space-y-2">
                {[
                  {
                    tab: "pos" as ActiveTab,
                    title: "Purchase Orders",
                    desc: `Create, approve & settle ${data.purchaseOrders.length} PO(s)`,
                    icon: ClipboardCheck,
                  },
                  {
                    tab: "grn" as ActiveTab,
                    title: "Goods Receipt (GRN / BAST)",
                    desc: `Inspect & receive goods (${data.grns.length} receipt(s))`,
                    icon: PackageCheck,
                  },
                  {
                    tab: "lots" as ActiveTab,
                    title: "Bank-Owned Inventory Lots",
                    desc: `${data.lots.length} total lot(s) available for financing`,
                    icon: Warehouse,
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

          <div className="rounded-lg border border-[#dee2e6] bg-white">
            <div className="flex items-center justify-between border-b border-[#e9ecef] px-5 py-3">
              <div>
                <h2 className="text-sm font-bold text-[#0f172a]">Recent Purchase Orders</h2>
                <p className="text-xs text-[#5b646c]">Latest {Math.min(5, data.purchaseOrders.length)} PO(s)</p>
              </div>
              <button
                type="button"
                onClick={() => setActiveTab("pos")}
                className="text-xs font-semibold text-[#0f4c3a] hover:underline"
              >
                View all POs →
              </button>
            </div>
            {data.purchaseOrders.length === 0 ? (
              <div className="px-5 py-6 text-center text-xs text-[#5b646c]">
                No purchase orders created yet.
              </div>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                    <tr>
                      <th className="px-4 py-2">PO ID</th>
                      <th className="px-4 py-2">Item</th>
                      <th className="px-4 py-2">Supplier</th>
                      <th className="px-4 py-2 text-right">Ordered Cost</th>
                      <th className="px-4 py-2">Status</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#f1f3f5]">
                    {data.purchaseOrders.slice(0, 5).map((po) => (
                      <tr
                        key={po.poId}
                        onClick={() => {
                          setSelectedPoId(po.poId);
                          setActiveTab("pos");
                        }}
                        className="cursor-pointer hover:bg-[#e6f4f1]/40"
                      >
                        <td className="px-4 py-2 font-mono font-bold text-[#0f4c3a]">{po.poId}</td>
                        <td className="px-4 py-2 text-[#212529]">{po.itemName}</td>
                        <td className="px-4 py-2 font-mono text-[#495057]">{po.supplierPartyId}</td>
                        <td className="px-4 py-2 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                          {formatUsd(po.orderedTotalCostMinor)}
                        </td>
                        <td className="px-4 py-2"><StatusBadge status={po.status} /></td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      )}

      {/* TAB 1: PURCHASE ORDERS & AP SETTLEMENT */}
      {activeTab === "pos" && (
        <div className="space-y-5">
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
            {/* Create PO Form */}
            <form
              onSubmit={handleCreatePo}
              className="space-y-3.5 rounded-lg border border-[#dee2e6] bg-white p-5"
            >
              <div className="flex items-center justify-between border-b border-slate-100 pb-3">
                <div className="flex items-center gap-2">
                  <Plus className="h-4 w-4 text-[#0F4C3A]" />
                  <h2 className="text-sm font-bold text-slate-900">
                    Create Purchase Order
                  </h2>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1">
                  <label
                    htmlFor="input-po-id"
                    className="text-xs font-semibold text-slate-700"
                  >
                    PO ID (optional)
                  </label>
                  <input
                    id="input-po-id"
                    type="text"
                    value={poIdInput}
                    onChange={(e) => setPoIdInput(e.target.value)}
                    placeholder="PO-2026-001"
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-po-supplier"
                    className="text-xs font-semibold text-slate-700"
                  >
                    Verified Supplier
                  </label>
                  {data.verifiedSuppliers.length > 0 ? (
                    <select
                      id="input-po-supplier"
                      value={supplierInput}
                      onChange={(e) => setSupplierInput(e.target.value)}
                      className="w-full max-w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    >
                      {data.verifiedSuppliers.map((s) => (
                        <option key={s.partyId} value={s.partyId}>
                          {s.partyId} — {s.legalName}
                        </option>
                      ))}
                    </select>
                  ) : (
                    <input
                      id="input-po-supplier"
                      type="text"
                      required
                      value={supplierInput}
                      onChange={(e) => setSupplierInput(e.target.value)}
                      placeholder="SUP-001 (verify in Parties & Offices)"
                      className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    />
                  )}
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <div className="space-y-1">
                  <label
                    htmlFor="input-po-sku"
                    className="text-xs font-semibold text-slate-700"
                  >
                    SKU
                  </label>
                  <input
                    id="input-po-sku"
                    type="text"
                    required
                    value={skuInput}
                    onChange={(e) => setSkuInput(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-po-batch"
                    className="text-xs font-semibold text-slate-700"
                  >
                    Batch ID
                  </label>
                  <input
                    id="input-po-batch"
                    type="text"
                    required
                    value={batchInput}
                    onChange={(e) => setBatchInput(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-po-warehouse"
                    className="text-xs font-semibold text-slate-700"
                  >
                    Warehouse
                  </label>
                  <input
                    id="input-po-warehouse"
                    type="text"
                    required
                    value={warehouseInput}
                    onChange={(e) => setWarehouseInput(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
              </div>

              <div className="space-y-1">
                <label
                  htmlFor="input-po-item-name"
                  className="text-xs font-semibold text-slate-700"
                >
                  Commodity / Item Description
                </label>
                <input
                  id="input-po-item-name"
                  type="text"
                  required
                  value={itemNameInput}
                  onChange={(e) => setItemNameInput(e.target.value)}
                  className="w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                />
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <div className="space-y-1">
                  <label
                    htmlFor="input-po-qty"
                    className="text-xs font-semibold text-slate-700"
                  >
                    Quantity (SPEC_UNIT)
                  </label>
                  <input
                    id="input-po-qty"
                    type="text"
                    required
                    value={orderedQtyInput}
                    onChange={(e) => setOrderedQtyInput(e.target.value)}
                    placeholder="10.000"
                    className="w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="input-po-unit-cost"
                    className="text-xs font-semibold text-slate-700"
                  >
                    Unit Cost (USD)
                  </label>
                  <input
                    id="input-po-unit-cost"
                    type="text"
                    required
                    value={unitCostInput}
                    onChange={(e) => setUnitCostInput(e.target.value)}
                    placeholder="500.00"
                    className="w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
                <div className="space-y-1">
                  <span className="block text-xs font-semibold text-slate-700">
                    PO Total Preview
                  </span>
                  <div className="rounded-lg border border-emerald-200 bg-emerald-50 px-2.5 py-2 font-mono text-xs font-bold text-emerald-900 tabular-nums">
                    {previewOrderTotalUsd}
                  </div>
                </div>
              </div>

              <label className="flex items-center gap-2 text-xs text-slate-600">
                <input
                  type="checkbox"
                  checked={submitImmediately}
                  onChange={(e) => setSubmitImmediately(e.target.checked)}
                  className="rounded border-slate-300 text-emerald-700 focus:ring-emerald-600"
                />
                <span>Submit immediately for approval (PENDING_APPROVAL)</span>
              </label>

              <button
                id="btn-create-po"
                type="submit"
                disabled={isPending}
                className="w-full rounded-md bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white transition hover:bg-[#0A3629] disabled:opacity-50"
              >
                Create Purchase Order
              </button>
            </form>

            {/* Selected PO Lifecycle & Supplier Settlement Console */}
            <div className="flex flex-col justify-between space-y-4 rounded-lg border border-[#dee2e6] bg-white overflow-hidden">
              {!selectedPo ? (
                <div className="flex flex-1 items-center justify-center rounded-lg border border-dashed border-[#ced4da] m-5 p-8 text-center text-xs text-[#334155]">
                  Create or select a Purchase Order to approve, cancel, receive
                  goods, or settle supplier payable.
                </div>
              ) : (
                <div className="space-y-4">
                  <StatusBarChevron
                    stages={buildPoStages(selectedPo.status)}
                    className="!static border-b border-[#dee2e6] bg-[#f8f9fa]"
                    actions={
                      <span
                        data-testid="selected-po-status"
                        className="inline-flex items-center"
                      >
                        <StatusBadge status={selectedPo.status} />
                      </span>
                    }
                  />
                  <div className="space-y-4 px-5 pb-5">
                  <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#dee2e6] pb-3">
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="font-mono text-sm font-bold text-[#0f172a]">
                          {selectedPo.poId}
                        </span>
                        <AssetUnitBadge assetCode="USD" />
                        <AssetUnitBadge assetCode="SPEC_UNIT" />
                      </div>
                      <p className="mt-0.5 text-xs text-[#334155]">
                        {selectedPo.itemName} · Supplier{" "}
                        <span className="font-mono">
                          {selectedPo.supplierPartyId}
                        </span>
                      </p>
                    </div>
                    <span className="font-mono text-xs text-[#64748b]">
                      v{selectedPo.version}
                    </span>
                  </div>

                  {/* PO Counters */}
                  <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
                    <div className="rounded-lg border border-slate-100 bg-slate-50 p-2.5">
                      <div className="text-[11px] text-slate-500">Ordered</div>
                      <div className="font-mono text-xs font-bold text-slate-900 tabular-nums">
                        {formatQty(selectedPo.orderedQtyMinor)}
                      </div>
                    </div>
                    <div className="rounded-lg border border-slate-100 bg-slate-50 p-2.5">
                      <div className="text-[11px] text-slate-500">Received</div>
                      <div className="font-mono text-xs font-bold text-emerald-800 tabular-nums">
                        {formatQty(selectedPo.receivedQtyMinor)}
                      </div>
                    </div>
                    <div className="rounded-lg border border-slate-100 bg-slate-50 p-2.5">
                      <div className="text-[11px] text-slate-500">
                        Capitalized AP
                      </div>
                      <div className="font-mono text-xs font-bold text-slate-900 tabular-nums">
                        {formatUsd(selectedPo.receivedTotalCostMinor)}
                      </div>
                    </div>
                    <div className="rounded-lg border border-slate-100 bg-slate-50 p-2.5">
                      <div className="text-[11px] text-slate-500">
                        Unsettled AP
                      </div>
                      <div className="font-mono text-xs font-bold text-amber-800 tabular-nums">
                        {formatUsd(remainingPayableMinor.toString())}
                      </div>
                    </div>
                  </div>

                  {/* Approval / Cancel Controls */}
                  {(selectedPo.status === "DRAFT" ||
                    selectedPo.status === "PENDING_APPROVAL" ||
                    selectedPo.status === "APPROVED") && (
                    <div className="space-y-2 rounded-lg border border-[#dee2e6] bg-slate-50/70 p-3">
                      <input
                        type="text"
                        aria-label="Approval, rejection, or cancellation reason"
                        value={decisionReason}
                        onChange={(e) => setDecisionReason(e.target.value)}
                        placeholder="Approval / rejection / cancellation reason"
                        className="w-full rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs text-slate-900"
                      />
                      <div className="flex flex-wrap gap-2">
                        {selectedPo.status === "DRAFT" && (
                          <button
                            id="btn-submit-po"
                            type="button"
                            disabled={isPending}
                            onClick={() =>
                              handleApproveDecision(selectedPo, "SUBMIT")
                            }
                            className="rounded-lg bg-[#0F4C3A] px-3 py-1.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:opacity-50"
                          >
                            Submit for Approval
                          </button>
                        )}
                        {selectedPo.status === "PENDING_APPROVAL" && (
                          <>
                            <button
                              id="btn-approve-po"
                              type="button"
                              disabled={isPending}
                              onClick={() =>
                                handleApproveDecision(selectedPo, "APPROVE")
                              }
                              className="rounded-lg bg-[#0F4C3A] px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:opacity-50"
                            >
                              Approve PO
                            </button>
                            <button
                              id="btn-reject-po"
                              type="button"
                              disabled={isPending}
                              onClick={() =>
                                handleApproveDecision(selectedPo, "REJECT")
                              }
                              className="rounded-lg border border-rose-300 bg-white px-3 py-1.5 text-xs font-semibold text-rose-800 hover:bg-rose-50 disabled:opacity-50"
                            >
                              Reject PO
                            </button>
                          </>
                        )}
                        {selectedPo.status === "APPROVED" && (
                          <button
                            type="button"
                            onClick={() => {
                              setGrnPoId(selectedPo.poId);
                              setActiveTab("grn");
                            }}
                            className="rounded-lg bg-[#0F4C3A] px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-[#0A3629]"
                          >
                            Go to Goods Receipt →
                          </button>
                        )}
                        {BigInt(selectedPo.receivedQtyMinor) === 0n && (
                          <button
                            id="btn-cancel-po"
                            type="button"
                            disabled={isPending}
                            onClick={() => handleCancelPo(selectedPo)}
                            className="rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 hover:bg-slate-100 disabled:opacity-50"
                          >
                            Cancel PO
                          </button>
                        )}
                      </div>
                    </div>
                  )}

                  {/* Supplier Payable Settlement Form */}
                  {(selectedPo.status === "PARTIALLY_RECEIVED" ||
                    selectedPo.status === "RECEIVED") &&
                    remainingPayableMinor > 0n && (
                      <form
                        onSubmit={handleSettleSupplier}
                        className="space-y-3 rounded-lg border border-emerald-200 bg-emerald-50/40 p-3.5"
                      >
                        <div className="flex items-center justify-between">
                          <span className="text-xs font-bold text-slate-900">
                            Settle Supplier Payable
                          </span>
                          <button
                            type="button"
                            onClick={() => {
                              const whole = remainingPayableMinor / 100n;
                              const cents = remainingPayableMinor % 100n;
                              setSettleAmountInput(
                                `${whole}.${cents.toString().padStart(2, "0")}`
                              );
                            }}
                            className="font-mono text-[11px] font-semibold text-emerald-800 underline"
                          >
                            Fill remaining ({formatUsd(remainingPayableMinor.toString())})
                          </button>
                        </div>

                        <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-2">
                          <div className="space-y-1">
                            <label
                              htmlFor="input-settle-amount"
                              className="text-[11px] font-semibold text-slate-700"
                            >
                              Settlement Amount (USD)
                            </label>
                            <input
                              id="input-settle-amount"
                              type="text"
                              required
                              value={settleAmountInput}
                              onChange={(e) =>
                                setSettleAmountInput(e.target.value)
                              }
                              className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs text-slate-900"
                            />
                          </div>
                          <div className="space-y-1">
                            <label
                              htmlFor="input-settle-channel"
                              className="text-[11px] font-semibold text-slate-700"
                            >
                              Payment Channel
                            </label>
                            <select
                              id="input-settle-channel"
                              value={settleChannelInput}
                              onChange={(e) =>
                                setSettleChannelInput(
                                  e.target.value as "WIRE" | "CASH_VAULT"
                                )
                              }
                              className="w-full max-w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs text-slate-900"
                            >
                              <option value="WIRE">
                                WIRE ({data.controlBalances.wireGlCode})
                              </option>
                              <option value="CASH_VAULT">
                                CASH_VAULT ({data.controlBalances.vaultGlCode})
                              </option>
                            </select>
                          </div>
                        </div>

                        <button
                          id="btn-settle-supplier"
                          type="submit"
                          disabled={isPending}
                          className="w-full rounded-md bg-[#0F4C3A] px-3.5 py-2 text-xs font-semibold text-white transition hover:bg-[#0A3629] disabled:opacity-50"
                        >
                          Settle Supplier Payable
                        </button>
                      </form>
                    )}
                  </div>
                </div>
              )}
            </div>
          </div>

          {/* Purchase Orders Table */}
          <div className="rounded-lg border border-[#dee2e6] bg-white overflow-hidden">
            <div className="flex items-center justify-between border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
              <h2 className="text-xs font-bold uppercase tracking-wide text-[#0f172a]">
                Purchase Order Register
              </h2>
              <div className="flex items-center gap-1.5">
                <AssetUnitBadge assetCode="SPEC_UNIT" />
                <AssetUnitBadge assetCode="USD" />
              </div>
            </div>
            <div className="overflow-x-auto max-h-[520px]">
              <table className="w-full text-left text-xs border-collapse">
                <thead className="sticky top-0 z-10 h-10 border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr>
                    <th className="px-3 py-2">PO ID</th>
                    <th className="px-3 py-2">Supplier &amp; SKU</th>
                    <th className="px-3 py-2 text-right">Qty (Recv / Ord)</th>
                    <th className="px-3 py-2 text-right">Rejected</th>
                    <th className="px-3 py-2 text-right">Cost (Recv / Ord)</th>
                    <th className="px-3 py-2 text-right">Settled</th>
                    <th className="px-3 py-2">Status</th>
                    <th className="px-3 py-2 text-right">Select</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {data.purchaseOrders.length === 0 ? (
                    <tr>
                      <td
                        colSpan={8}
                        className="px-4 py-8 text-center text-[#334155]"
                      >
                        No purchase orders yet. Create a PO above against a
                        verified supplier (e.g. SUP-001).
                      </td>
                    </tr>
                  ) : (
                    data.purchaseOrders.map((po) => {
                      const isSelected = po.poId === effectiveSelectedPoId;
                      return (
                        <tr
                          key={po.poId}
                          data-testid={`po-row-${po.poId}`}
                          className={`h-10 transition-colors ${
                            isSelected ? "bg-[#e6f0ec]/70" : "hover:bg-[#f8f9fa]"
                          }`}
                        >
                          <td className="px-3 py-2 font-mono font-bold text-[#0f172a] whitespace-nowrap">
                            {po.poId}
                          </td>
                          <td className="px-3 py-2">
                            <div className="font-mono font-semibold text-[#0f172a]">
                              {po.sku} · {po.batchId}
                            </div>
                            <div className="text-[11px] text-[#334155]">
                              {po.supplierPartyId} · {po.warehouseId}
                            </div>
                          </td>
                          <td className="px-3 py-2 text-right font-mono mizan-tabular text-[#0f172a] whitespace-nowrap">
                            {formatQty(po.receivedQtyMinor)} /{" "}
                            {formatQty(po.orderedQtyMinor)}
                          </td>
                          <td className="px-3 py-2 text-right font-mono mizan-tabular text-[#334155] whitespace-nowrap">
                            {formatQty(po.rejectedQtyMinor)}
                          </td>
                          <td className="px-3 py-2 text-right font-mono mizan-tabular text-[#0f172a] whitespace-nowrap">
                            {formatUsd(po.receivedTotalCostMinor)} /{" "}
                            {formatUsd(po.orderedTotalCostMinor)}
                          </td>
                          <td className="px-3 py-2 text-right font-mono font-semibold mizan-tabular text-[#0f4c3a] whitespace-nowrap">
                            {formatUsd(po.settledAmountMinor)}
                          </td>
                          <td className="px-3 py-2">
                            <StatusBadge status={po.status} />
                          </td>
                          <td className="px-3 py-2 text-right">
                            <button
                              type="button"
                              onClick={() => setSelectedPoId(po.poId)}
                              className={`rounded border px-2.5 py-1 text-[11px] font-semibold transition ${
                                isSelected
                                  ? "border-[#0f4c3a] bg-[#0f4c3a] text-white"
                                  : "border-[#ced4da] bg-white text-[#0a5c56] hover:bg-[#e6f0ec]"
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

          {/* Supplier Settlements History */}
          {data.settlements.length > 0 && (
            <div className="rounded-lg border border-[#dee2e6] bg-white">
              <div className="border-b border-[#dee2e6] px-5 py-3">
                <h2 className="text-sm font-bold text-slate-900">
                  Supplier Settlement Log ({data.settlements.length})
                </h2>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#dee2e6] bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
                    <tr>
                      <th className="px-4 py-2">Settlement ID</th>
                      <th className="px-4 py-2">PO ID</th>
                      <th className="px-4 py-2">Channel</th>
                      <th className="px-4 py-2">Amount</th>
                      <th className="px-4 py-2">Journal ID</th>
                      <th className="px-4 py-2">Settled By</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 font-mono">
                    {data.settlements.map((s) => (
                      <tr key={s.settlementId}>
                        <td className="px-4 py-2.5 font-bold text-slate-900">
                          {s.settlementId}
                        </td>
                        <td className="px-4 py-2.5 text-slate-700">{s.poId}</td>
                        <td className="px-4 py-2.5 text-slate-700">
                          {s.paymentType}
                        </td>
                        <td className="px-4 py-2.5 font-semibold text-emerald-800 tabular-nums">
                          {formatUsd(s.amountMinor)}
                        </td>
                        <td className="px-4 py-2.5 text-[11px] text-slate-600">
                          {s.journalId}
                        </td>
                        <td className="px-4 py-2.5 text-slate-600">
                          {s.settledByUserId}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      )}

      {/* TAB 2: GOODS RECEIPT & INSPECTION */}
      {activeTab === "grn" && (
        <div className="space-y-5">
          <form
            onSubmit={handleReceiveGoods}
            className="space-y-4 rounded-lg border border-[#dee2e6] bg-white p-5"
          >
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 pb-3">
              <div className="flex items-center gap-2">
                <PackageCheck className="h-4 w-4 text-[#0F4C3A]" />
                <h2 className="text-sm font-bold text-slate-900">
                  Record Goods Receipt Note (GRN) &amp; Quality Inspection
                </h2>
              </div>
              <span className="font-mono text-[11px] text-slate-400">
                DR 1430 / CR 2210 · DR 1410 / CR 1430
              </span>
            </div>

            {receivablePos.length === 0 ? (
              <div className="rounded-lg border border-dashed border-[#dee2e6] p-6 text-center text-xs text-slate-500">
                No APPROVED or PARTIALLY_RECEIVED Purchase Orders awaiting
                delivery. Create and approve a PO on the Purchase Orders tab
                first.
              </div>
            ) : (
              <>
                <div className="grid grid-cols-1 gap-3 md:grid-cols-4">
                  <div className="space-y-1 md:col-span-2">
                    <label
                      htmlFor="input-grn-po"
                      className="text-xs font-semibold text-slate-700"
                    >
                      Purchase Order
                    </label>
                    <select
                      id="input-grn-po"
                      value={effectiveGrnPoId}
                      onChange={(e) => setGrnPoId(e.target.value)}
                      className="w-full max-w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                    >
                      {receivablePos.map((p) => {
                        const rem =
                          BigInt(p.orderedQtyMinor) -
                          BigInt(p.receivedQtyMinor);
                        return (
                          <option key={p.poId} value={p.poId}>
                            {p.poId} — {p.sku} (Rem: {formatQty(rem.toString())})
                          </option>
                        );
                      })}
                    </select>
                  </div>

                  <div className="space-y-1">
                    <label
                      htmlFor="input-grn-accepted"
                      className="text-xs font-semibold text-slate-700"
                    >
                      Accepted Qty (SPEC_UNIT)
                    </label>
                    <input
                      id="input-grn-accepted"
                      type="text"
                      required
                      value={grnAcceptedInput}
                      onChange={(e) => setGrnAcceptedInput(e.target.value)}
                      placeholder="6.000"
                      className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    />
                  </div>

                  <div className="space-y-1">
                    <label
                      htmlFor="input-grn-rejected"
                      className="text-xs font-semibold text-slate-700"
                    >
                      Rejected / Damaged Qty
                    </label>
                    <input
                      id="input-grn-rejected"
                      type="text"
                      required
                      value={grnRejectedInput}
                      onChange={(e) => setGrnRejectedInput(e.target.value)}
                      placeholder="0.000"
                      className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    />
                  </div>
                </div>

                <div className="grid grid-cols-1 gap-3 md:grid-cols-3">
                  <div className="space-y-1 md:col-span-2">
                    <label
                      htmlFor="input-grn-reason"
                      className="text-xs font-semibold text-slate-700"
                    >
                      Inspection / Rejection Reason (required if Rejected &gt; 0)
                    </label>
                    <input
                      id="input-grn-reason"
                      type="text"
                      value={grnRejectionReason}
                      onChange={(e) => setGrnRejectionReason(e.target.value)}
                      placeholder="Optional inspection note; mandatory when rejecting damaged goods"
                      className="w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    />
                  </div>

                  <div className="flex items-end">
                    <button
                      id="btn-receive-goods"
                      type="submit"
                      disabled={isPending}
                      className="w-full rounded-md bg-[#0F4C3A] px-4 py-2 text-xs font-semibold text-white transition hover:bg-[#0A3629] disabled:opacity-50"
                    >
                      Record Goods Receipt
                    </button>
                  </div>
                </div>
              </>
            )}
          </form>

          {/* GRN Log Table */}
          <div className="rounded-lg border border-[#dee2e6] bg-white overflow-hidden">
            <div className="flex items-center justify-between border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
              <h2 className="text-xs font-bold uppercase tracking-wide text-[#0f172a]">
                Goods Receipt &amp; Inspection History
              </h2>
              <div className="flex items-center gap-1.5">
                <AssetUnitBadge assetCode="SPEC_UNIT" />
                <AssetUnitBadge assetCode="USD" />
              </div>
            </div>
            <div className="overflow-x-auto max-h-[520px]">
              <table className="w-full text-left text-xs border-collapse">
                <thead className="sticky top-0 z-10 h-10 border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                  <tr>
                    <th className="px-3 py-2">GRN ID</th>
                    <th className="px-3 py-2">PO &amp; Lot</th>
                    <th className="px-3 py-2 text-right">Accepted</th>
                    <th className="px-3 py-2 text-right">Rejected (Audit)</th>
                    <th className="px-3 py-2 text-right">Capitalized Cost</th>
                    <th className="px-3 py-2">Journal ID</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#dee2e6]">
                  {data.grns.length === 0 ? (
                    <tr>
                      <td
                        colSpan={6}
                        className="px-4 py-8 text-center text-[#334155]"
                      >
                        No goods receipt notes recorded yet.
                      </td>
                    </tr>
                  ) : (
                    data.grns.map((g) => (
                      <tr
                        key={g.grnId}
                        data-testid={`grn-row-${g.grnId}`}
                        className="h-10 hover:bg-[#f8f9fa]"
                      >
                        <td className="px-3 py-2 font-mono font-bold text-[#0f172a] whitespace-nowrap">
                          {g.grnId}
                        </td>
                        <td className="px-3 py-2">
                          <div className="font-mono font-semibold text-[#0f172a]">
                            {g.poId} · {g.sku}
                          </div>
                          <div className="font-mono text-[11px] text-[#334155]">
                            {g.lotId}
                          </div>
                        </td>
                        <td className="px-3 py-2 text-right font-mono font-semibold text-[#0f4c3a] mizan-tabular whitespace-nowrap">
                          {formatQty(g.acceptedQtyMinor)}
                        </td>
                        <td className="px-3 py-2 text-right">
                          <div className="font-mono text-[#9a6b01] mizan-tabular whitespace-nowrap">
                            {formatQty(g.rejectedQtyMinor)}
                          </div>
                          {g.rejectionReason && (
                            <div className="text-[11px] text-[#334155]">
                              {g.rejectionReason}
                            </div>
                          )}
                        </td>
                        <td className="px-3 py-2 text-right font-mono font-semibold text-[#0f172a] mizan-tabular whitespace-nowrap">
                          {formatUsd(g.receiptCostMinor)}
                        </td>
                        <td className="px-3 py-2 font-mono text-[11px] text-[#334155]">
                          {g.journalId ?? "INSPECTION_ONLY (Zero Ledger)"}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* TAB 3: BANK-OWNED INVENTORY LOTS */}
      {activeTab === "lots" && (
        <div className="rounded-lg border border-[#dee2e6] bg-white overflow-hidden">
          <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2.5">
            <div>
              <h2 className="text-xs font-bold uppercase tracking-wide text-[#0f172a]">
                Verified Bank-Owned Warehouse Inventory Lots (Qabd)
              </h2>
              <p className="text-[11px] text-[#334155]">
                Deterministic SKU/batch stock eligible for Murabaha sale or
                Salam spot liquidation. Quantities in SPEC_UNIT scale 3 (1000 =
                1.000 unit).
              </p>
            </div>
            <div className="flex items-center gap-1.5">
              <AssetUnitBadge assetCode="SPEC_UNIT" />
              <AssetUnitBadge assetCode="USD" />
            </div>
          </div>

          <div className="overflow-x-auto max-h-[520px]">
            <table className="w-full text-left text-xs border-collapse">
              <thead className="sticky top-0 z-10 h-10 border-b border-[#dee2e6] bg-[#f8f9fa] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                <tr>
                  <th className="px-3 py-2">Lot ID &amp; Item</th>
                  <th className="px-3 py-2">Source / GL Role</th>
                  <th className="px-3 py-2 text-right">Owned Qty</th>
                  <th className="px-3 py-2 text-right">Total Carrying Cost</th>
                  <th className="px-3 py-2 text-right">Weighted Avg / Unit</th>
                  <th className="px-3 py-2">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#dee2e6]">
                {data.lots.length === 0 ? (
                  <tr>
                    <td
                      colSpan={6}
                      className="px-4 py-8 text-center text-[#334155]"
                    >
                      No bank-owned inventory lots yet. Receive accepted goods
                      via GRN to capitalize stock into GL{" "}
                      {data.controlBalances.inventoryGlCode}.
                    </td>
                  </tr>
                ) : (
                  data.lots.map((lot) => (
                    <tr
                      key={lot.lotId}
                      data-testid={`lot-row-${lot.lotId}`}
                      className="h-10 hover:bg-[#f8f9fa]"
                    >
                      <td className="px-3 py-2">
                        <div className="font-mono font-bold text-[#0f172a]">
                          {lot.lotId}
                        </div>
                        <div className="text-[11px] text-[#334155]">
                          {lot.itemName}
                        </div>
                      </td>
                      <td className="px-3 py-2 font-mono text-[11px]">
                        <div className="font-semibold text-[#0f172a]">
                          {lot.sourceType}
                        </div>
                        <div className="text-[#0a5c56]">
                          {lot.sourceGlRole}
                        </div>
                      </td>
                      <td className="px-3 py-2 text-right font-mono mizan-tabular">
                        <div className="font-bold text-[#0f172a]">
                          {formatQty(lot.ownedQtyMinor)}
                        </div>
                        <div
                          data-testid="lot-owned-minor"
                          className="sr-only"
                        >
                          minor: {lot.ownedQtyMinor}
                        </div>
                      </td>
                      <td className="px-3 py-2 text-right font-mono mizan-tabular">
                        <div className="font-bold text-[#0f172a]">
                          {formatUsd(lot.totalCostMinor)}
                        </div>
                        <div
                          data-testid="lot-cost-minor"
                          className="sr-only"
                        >
                          minor: {lot.totalCostMinor}
                        </div>
                      </td>
                      <td className="px-3 py-2 text-right font-mono mizan-tabular text-[#334155]">
                        {formatUsd(lot.weightedAvgUnitCostMinor)}
                      </td>
                      <td className="px-3 py-2">
                        <StatusBadge status={lot.status} />
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}
      </div>
    </motion.div>
  );
}
