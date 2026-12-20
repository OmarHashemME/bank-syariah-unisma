"use client";

import { useMemo, useRef, useState, useTransition } from "react";
import dynamic from "next/dynamic";
import { motion } from "motion/react";
import {
  AlertTriangle,
  ArrowDownUp,
  ArrowRight,
  BookOpen,
  Calendar,
  CheckCircle2,
  ClipboardCheck,
  Clock,
  FileSpreadsheet,
  FileWarning,
  Gift,
  HeartHandshake,
  LayoutDashboard,
  Package,
  RefreshCw,
  RotateCcw,
  Scale,
  ShieldAlert,
  ShieldCheck,
  Sprout,
  Store,
  TrendingDown,
} from "lucide-react";
import type {
  SalamControlBalancesDto,
  SalamDeliveryDto,
  SalamSellerOptionDto,
} from "./SalamWorkbenchPanel";
import type {
  SalamLifecycleContractDto,
  SalamPartBGlBalancesDto,
  SalamSpotSaleDto,
} from "./SalamLifecyclePanel";

const SalamWorkbenchPanel = dynamic(
  () => import("./SalamWorkbenchPanel").then((m) => m.SalamWorkbenchPanel),
  {
    loading: () => (
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        <div className="h-[420px] animate-pulse rounded-lg border border-[#dee2e6] bg-white p-5" />
        <div className="h-[420px] animate-pulse rounded-lg border border-[#dee2e6] bg-white p-5" />
      </div>
    ),
  }
);

const SalamLifecyclePanel = dynamic(
  () => import("./SalamLifecyclePanel").then((m) => m.SalamLifecyclePanel),
  {
    loading: () => (
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        <div className="h-[420px] animate-pulse rounded-lg border border-[#dee2e6] bg-white p-5" />
        <div className="h-[420px] animate-pulse rounded-lg border border-[#dee2e6] bg-white p-5" />
      </div>
    ),
  }
);
import { formatMinor, type AssetCode } from "@/lib/money";
import { getOjkKolektibilitas } from "@/components/bss/bss-directory";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  StatusBarChevron,
  type StatusStage,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import {
  accrueMurabahaMarginAction,
  applyMurabahaOverdueAction,
  earlySettleMurabahaAction,
  executeMurabahaContractAction,
  getContractsWorkbenchDataAction,
  provisionMurabahaParAction,
  recoverWriteOffMurabahaAction,
  repayMurabahaContractAction,
  rescheduleMurabahaAction,
  reverseMurabahaTxAction,
  writeOffMurabahaAction,
} from "./actions";

export interface MurabahaContractDto {
  contractId: string;
  contractNumber: string;
  officeId: string;
  officeHierarchy: string;
  partyId: string;
  productCode: "MRB-RETAIL-01";
  assetCode: "USD";
  status:
    | "ACTIVE"
    | "CLOSED_PAID"
    | "CLOSED_EARLY_IBRA"
    | "WRITTEN_OFF"
    | "WRITTEN_OFF_RECOVERED";
  lotId: string;
  skuId: string;
  qtyMinor: string;
  inventorySourceGlRole: "INVENTORY_ASSET" | "SALAM_INVENTORY";
  costPriceMinor: string;
  marginMinor: string;
  totalSalePriceMinor: string;
  installmentCount: number;
  originationBusinessDate: string;
  firstDueDate: string;
  maturityDate: string;
  paidPrincipalMinor: string;
  paidMarginMinor: string;
  outstandingPrincipalMinor: string;
  accruedMarginMinor: string;
  unaccruedMarginMinor: string;
  ibraRebateMinor: string;
  outstandingDeferredMarginMinor: string;
  outstandingTawidhMinor: string;
  overpaymentSuspenseMinor: string;
  daysPastDue: number;
  parBucket: string;
  currentAllowanceMinor: string;
  writtenOffPrincipalMinor: string;
  writtenOffMarginMinor: string;
  recoveredPrincipalMinor: string;
  rescheduleCount: number;
  allocationWaterfall: string[];
  originationJournalEntryId: string;
  closedBusinessDate: string | null;
  version: number;
  createdByUserId: string;
  createdAt: string;
  updatedAt: string;
}

export interface MurabahaInstallmentDto {
  installmentId: string;
  contractId: string;
  officeId: string;
  seq: number;
  scheduleVersion: number;
  dueDate: string;
  principalDueMinor: string;
  marginDueMinor: string;
  totalDueMinor: string;
  paidPrincipalMinor: string;
  paidMarginMinor: string;
  waivedIbraMarginMinor: string;
  writtenOffPrincipalMinor: string;
  writtenOffMarginMinor: string;
  accruedMarginMinor: string;
  accrualJournalEntryId: string | null;
  status: string;
  paidBusinessDate: string | null;
  version: number;
}

export interface MurabahaTransactionDto {
  txId: string;
  contractId: string;
  officeId: string;
  seqNo: number;
  txType: string;
  businessDate: string;
  paymentType: string | null;
  sourceAccountId: string | null;
  tellerSessionId: string | null;
  totalAmountMinor: string;
  principalPortionMinor: string;
  marginPortionMinor: string;
  tawidhPortionMinor: string;
  overpaymentSuspenseDeltaMinor: string;
  ibraRebateMinor: string;
  journalEntryId: string;
  reversed: boolean;
  reversedByTxId: string | null;
  reversesTxId: string | null;
  note: string;
  createdByUserId: string;
  createdAt: string;
}

export interface InventoryLotOptionDto {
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
  status: "AVAILABLE" | "DEPLETED";
}

export interface ActiveCustomerOptionDto {
  partyId: string;
  legalName: string;
  officeId: string;
  solvencyStatus: string;
  singleObligorOverrideLimitMinor: string | null;
}

export interface MurabahaControlBalancesDto {
  inventoryGlCode: string;
  inventoryMinor: string;
  receivableControlGlCode: string;
  receivableControlMinor: string;
  deferredMarginRecvGlCode: string;
  deferredMarginRecvMinor: string;
  unearnedMarginGlCode: string;
  unearnedMarginMinor: string;
  recognizedMarginGlCode: string;
  recognizedMarginMinor: string;
  lossAllowanceGlCode: string;
  lossAllowanceMinor: string;
  charityTazirGlCode: string;
  charityTazirMinor: string;
}

export interface DepositAccountOptionDto {
  accountId: string;
  accountNumber: string;
  partyId: string;
  availableBalanceMinor: string;
  ledgerBalanceMinor: string;
  status: string;
}

export interface OpenTellerSessionOptionDto {
  sessionId: string;
  tellerUserId: string;
  expectedCashMinor: string;
  businessDate: string;
}

export interface MurabahaOverdueEventDto {
  eventId: string;
  contractId: string;
  officeId: string;
  partyId: string;
  policyMode: "TAZIR_CHARITY" | "TAWIDH_RECOVERY" | "NEUTRAL_COMPARISON";
  amountMinor: string;
  solvencyVerified: boolean;
  partySolvencyStatusSnapshot: string;
  actualCostEvidenceRef: string | null;
  verifiedDirectCostMinor: string | null;
  simulationTag: "NON_SHARIAH_COMPARISON" | null;
  journalEntryId: string;
  businessDate: string;
  createdByUserId: string;
  createdAt: string;
}

export interface MurabahaLifecycleGlBalancesDto {
  provisionExpenseGlCode: string;
  provisionExpenseMinor: string;
  writeOffExpenseGlCode: string;
  writeOffExpenseMinor: string;
  tawidhReceivableGlCode: string;
  tawidhReceivableMinor: string;
  tawidhRecoveryIncomeGlCode: string;
  tawidhRecoveryIncomeMinor: string;
  badDebtRecoveryGlCode: string;
  badDebtRecoveryMinor: string;
}

export interface ContractsWorkbenchState {
  tenantId: string;
  epochId: string;
  officeId: string;
  actorId: string;
  role: string;
  businessDate: string;
  dayStatus: string;
  defaultFirstDueDate: string;
  defaultSalamMaturityDate: string;
  murabahaAccountingRegime: string;
  murabahaProductStatus: string;
  contracts: MurabahaContractDto[];
  installments: MurabahaInstallmentDto[];
  transactions: MurabahaTransactionDto[];
  inventoryLots: InventoryLotOptionDto[];
  activeCustomers: ActiveCustomerOptionDto[];
  eligibleSalamSellers: SalamSellerOptionDto[];
  depositAccounts: DepositAccountOptionDto[];
  openTellerSessions: OpenTellerSessionOptionDto[];
  overpaymentSuspenseGlCode: string;
  overpaymentSuspenseMinor: string;
  controlBalances: MurabahaControlBalancesDto;
  overdueEvents: MurabahaOverdueEventDto[];
  lifecycleBalances: MurabahaLifecycleGlBalancesDto;
  salamContracts: SalamLifecycleContractDto[];
  salamDeliveries: SalamDeliveryDto[];
  salamControlBalances: SalamControlBalancesDto;
  salamSpotSales: SalamSpotSaleDto[];
  salamPartBBalances: SalamPartBGlBalancesDto;
  partialLoadErrors?: string[];
}

interface Props {
  initialData: ContractsWorkbenchState;
  initialError: string | null;
  mode?: "all" | "murabaha" | "salam";
}

type ContractsTab =
  | "murabaha_overview"
  | "murabaha_origination"
  | "murabaha_repayment"
  | "murabaha_ibra_reversal"
  | "murabaha_accruals_overdue"
  | "murabaha_par_recovery"
  | "murabaha_portfolio"
  | "murabaha_sharia"
  | "salam_overview"
  | "salam_advance_delivery"
  | "salam_lifecycle"
  | "salam_sharia";

type PaymentChannelOption = "VAULT" | "WIRE" | "TELLER" | "DEPOSIT_AUTO";
type OverduePolicyOption = "TAZIR_CHARITY" | "TAWIDH_RECOVERY";

interface FeedbackBanner {
  tone: "success" | "warning" | "error";
  code?: string;
  message: string;
}

function fmtAsset(
  minorStr: string | bigint | null | undefined,
  asset: AssetCode
): string {
  const val =
    typeof minorStr === "bigint" ? minorStr : BigInt(minorStr || "0");
  return formatMinor(val, asset);
}

function parseSafeDecimalMinor(raw: string, decimals: number): bigint | null {
  const trimmed = raw.trim();
  if (!trimmed) return null;
  const re = new RegExp(`^\\d+(?:\\.\\d{1,${decimals}})?$`);
  if (!re.test(trimmed)) return null;
  const [whole, frac = ""] = trimmed.split(".");
  const factor = 10n ** BigInt(decimals);
  return BigInt(whole) * factor + BigInt(frac.padEnd(decimals, "0"));
}

function contractStatusStyle(status: string): string {
  switch (status) {
    case "ACTIVE":
      return "border-emerald-200 bg-emerald-50 text-emerald-800";
    case "CLOSED_PAID":
    case "CLOSED_EARLY_IBRA":
      return "border-sky-200 bg-sky-50 text-sky-800";
    case "WRITTEN_OFF":
      return "border-rose-200 bg-rose-50 text-rose-800";
    case "WRITTEN_OFF_RECOVERED":
      return "border-amber-200 bg-amber-50 text-amber-800";
    default:
      return "border-slate-300 bg-slate-100 text-slate-700";
  }
}

function installmentStatusStyle(status: string): string {
  switch (status) {
    case "PAID":
      return "border-emerald-200 bg-emerald-50 text-emerald-800";
    case "PARTIALLY_PAID":
      return "border-sky-200 bg-sky-50 text-sky-800";
    case "OVERDUE":
      return "border-rose-200 bg-rose-50 text-rose-800";
    case "WAIVED_IBRA":
      return "border-indigo-200 bg-indigo-50 text-indigo-800";
    case "SCHEDULED":
      return "border-slate-200 bg-slate-50 text-slate-700";
    default:
      return "border-slate-300 bg-slate-100 text-slate-600";
  }
}

export function ContractsWorkbench({ initialData, initialError, mode = "all" }: Props) {
  const [data, setData] = useState<ContractsWorkbenchState>(initialData);
  const [activeTab, setActiveTab] = useState<ContractsTab>(
    mode === "salam" ? "salam_overview" : "murabaha_overview"
  );
  useSyncAppSubMenu(activeTab, setActiveTab);
  const showMurabahaTabs = mode !== "salam";
  const showSalamTabs = mode !== "murabaha";
  const [feedback, setFeedback] = useState<FeedbackBanner | null>(
    initialError ? { tone: "error", message: initialError } : null
  );
  const inFlightRef = useRef(false);
  const [isPending, startTransition] = useTransition();

  // Origination form state
  const defaultCustomer =
    initialData.activeCustomers.find((c) => c.partyId === "CUST-001")
      ?.partyId ??
    initialData.activeCustomers[0]?.partyId ??
    "CUST-001";
  const defaultLot =
    initialData.inventoryLots.find((l) => l.status === "AVAILABLE")?.lotId ??
    initialData.inventoryLots[0]?.lotId ??
    "";

  const [partyId, setPartyId] = useState(defaultCustomer);
  const [lotId, setLotId] = useState(defaultLot);
  const [qtyStr, setQtyStr] = useState("2.000");
  const [marginStr, setMarginStr] = useState("150.00");
  const [installmentCount, setInstallmentCount] = useState("3");
  const [firstDueDate, setFirstDueDate] = useState(
    initialData.defaultFirstDueDate
  );
  const [note, setNote] = useState("Retail Murabaha financing origination");

  const [selectedContractId, setSelectedContractId] = useState<string>(
    initialData.contracts[0]?.contractId ?? ""
  );

  // Repayment Waterfall form state (Step 08B)
  const [repayAmountStr, setRepayAmountStr] = useState("200.00");
  const [repayPaymentType, setRepayPaymentType] =
    useState<PaymentChannelOption>("VAULT");
  const [repayAccountId, setRepayAccountId] = useState(
    initialData.depositAccounts[0]?.accountId ?? ""
  );
  const [repayTellerSessionId, setRepayTellerSessionId] = useState(
    initialData.openTellerSessions[0]?.sessionId ?? ""
  );
  const [repayNote, setRepayNote] = useState(
    "Murabaha installment repayment via waterfall"
  );

  // Early Settlement (Ibra) form state (Step 08B)
  const [ibraRebateStr, setIbraRebateStr] = useState("50.00");
  const [ibraPaymentType, setIbraPaymentType] =
    useState<PaymentChannelOption>("VAULT");
  const [ibraAccountId, setIbraAccountId] = useState(
    initialData.depositAccounts[0]?.accountId ?? ""
  );
  const [ibraTellerSessionId, setIbraTellerSessionId] = useState(
    initialData.openTellerSessions[0]?.sessionId ?? ""
  );
  const [ibraNote, setIbraNote] = useState(
    "Discretionary voluntary Ibra early settlement"
  );

  // LIFO Reversal form state (Step 08B)
  const [reversalReason, setReversalReason] = useState(
    "Duplicate or erroneous posting reversed under strict LIFO control"
  );

  // Part C: Periodic Accrual & Overdue Ta'zir/Ta'widh form state (Step 08C)
  const [accrueNextUnaccrued, setAccrueNextUnaccrued] = useState(true);
  const [overduePolicyMode, setOverduePolicyMode] =
    useState<OverduePolicyOption>("TAZIR_CHARITY");
  const [overdueAmountStr, setOverdueAmountStr] = useState("25.00");
  const [overduePaymentType, setOverduePaymentType] =
    useState<PaymentChannelOption>("VAULT");
  const [overdueAccountId, setOverdueAccountId] = useState(
    initialData.depositAccounts[0]?.accountId ?? ""
  );
  const [overdueTellerSessionId, setOverdueTellerSessionId] = useState(
    initialData.openTellerSessions[0]?.sessionId ?? ""
  );
  const [tazirSolvencyVerified, setTazirSolvencyVerified] = useState(false);
  const [tawidhEvidenceRef, setTawidhEvidenceRef] = useState(
    "LEGAL-INV-2026-001"
  );
  const [tawidhDirectCostStr, setTawidhDirectCostStr] = useState("40.00");
  const [tawidhCollectImmediately, setTawidhCollectImmediately] =
    useState(false);

  // Part C: PAR, Zero-Riba Reschedule, Write-Off & Recovery form state (Step 08C)
  const [reschedCount, setReschedCount] = useState("4");
  const [reschedFirstDueDate, setReschedFirstDueDate] = useState(
    initialData.defaultFirstDueDate
  );
  const [reschedReason, setReschedReason] = useState(
    "Approved hardship tenor extension under Shariah Zero-Riba policy"
  );
  const [writeOffReason, setWriteOffReason] = useState(
    "Credit committee approved full write-off following sustained delinquency"
  );
  const [recoveryAmountStr, setRecoveryAmountStr] = useState("300.00");
  const [recoveryPaymentType, setRecoveryPaymentType] =
    useState<PaymentChannelOption>("VAULT");
  const [recoveryAccountId, setRecoveryAccountId] = useState(
    initialData.depositAccounts[0]?.accountId ?? ""
  );
  const [recoveryTellerSessionId, setRecoveryTellerSessionId] = useState(
    initialData.openTellerSessions[0]?.sessionId ?? ""
  );
  const [recoveryNote, setRecoveryNote] = useState(
    "Post-write-off cash recovery received"
  );

  const effectiveLotId = useMemo(() => {
    if (data.inventoryLots.some((l) => l.lotId === lotId)) return lotId;
    return (
      data.inventoryLots.find((l) => l.status === "AVAILABLE")?.lotId ??
      data.inventoryLots[0]?.lotId ??
      ""
    );
  }, [data.inventoryLots, lotId]);

  const selectedLot = useMemo(
    () => data.inventoryLots.find((l) => l.lotId === effectiveLotId) ?? null,
    [data.inventoryLots, effectiveLotId]
  );

  const effectiveContractId = useMemo(() => {
    if (data.contracts.some((c) => c.contractId === selectedContractId)) {
      return selectedContractId;
    }
    return data.contracts[0]?.contractId ?? "";
  }, [data.contracts, selectedContractId]);

  const selectedContract = useMemo(
    () =>
      data.contracts.find((c) => c.contractId === effectiveContractId) ?? null,
    [data.contracts, effectiveContractId]
  );

  const selectedInstallments = useMemo(
    () =>
      data.installments
        .filter((i) => i.contractId === effectiveContractId)
        .sort((a, b) => a.seq - b.seq),
    [data.installments, effectiveContractId]
  );

  const selectedTransactions = useMemo(
    () =>
      data.transactions
        .filter((t) => t.contractId === effectiveContractId)
        .sort((a, b) => b.seqNo - a.seqNo),
    [data.transactions, effectiveContractId]
  );

  // Live exact BigInt origination preview (zero floating point)
  const originationPreview = useMemo(() => {
    const parsedQty = parseSafeDecimalMinor(qtyStr, 3);
    const parsedMargin = parseSafeDecimalMinor(marginStr, 2);
    const count = Number.parseInt(installmentCount, 10);

    if (!selectedLot || parsedQty === null || parsedQty <= 0n || parsedMargin === null) {
      return null;
    }

    const ownedQty = BigInt(selectedLot.ownedQtyMinor);
    const reservedQty = BigInt(selectedLot.reservedQtyMinor);
    const availQty = ownedQty - reservedQty;
    const totalCost = BigInt(selectedLot.totalCostMinor);
    const insufficientInventory = parsedQty > availQty || selectedLot.status !== "AVAILABLE";

    const costMinor =
      !insufficientInventory && ownedQty > 0n
        ? parsedQty === ownedQty
          ? totalCost
          : (totalCost * parsedQty) / ownedQty
        : null;
    const saleMinor = costMinor !== null ? costMinor + parsedMargin : null;

    let finalPrincipalRem = 0n;
    let finalMarginRem = 0n;
    if (
      costMinor !== null &&
      Number.isInteger(count) &&
      count >= 1 &&
      count <= 360
    ) {
      const nBig = BigInt(count);
      finalPrincipalRem = costMinor % nBig;
      finalMarginRem = parsedMargin % nBig;
    }

    return {
      parsedQty,
      availQty,
      insufficientInventory,
      costMinor,
      marginMinor: parsedMargin,
      saleMinor,
      requiresChecker: saleMinor !== null && saleMinor >= 2500000n,
      finalPrincipalRem,
      finalMarginRem,
    };
  }, [selectedLot, qtyStr, marginStr, installmentCount]);

  // Schedule sum verification for selected contract
  const selectedScheduleSums = useMemo(() => {
    let sumP = 0n;
    let sumM = 0n;
    let sumT = 0n;
    for (const inst of selectedInstallments) {
      if (inst.status === "SUPERSEDED_RESCHEDULE") continue;
      sumP += BigInt(inst.principalDueMinor);
      sumM += BigInt(inst.marginDueMinor);
      sumT += BigInt(inst.totalDueMinor);
    }
    return { sumP, sumM, sumT };
  }, [selectedInstallments]);

  async function refreshData(selectId?: string) {
    try {
      const res = await getContractsWorkbenchDataAction();
      if (res.ok) {
        const next = res.data as unknown as ContractsWorkbenchState;
        setData(next);
        if (selectId) {
          setSelectedContractId(selectId);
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
            ? `Network/server error while refreshing contracts workbench: ${err.message}`
            : "Network/server error while refreshing contracts workbench.",
      });
    }
  }

  function handleExecuteMurabaha(e: React.FormEvent) {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    const count = Number.parseInt(installmentCount, 10);
    startTransition(async () => {
      try {
        const res = await executeMurabahaContractAction({
          partyId,
          lotId: effectiveLotId,
          qtyStr,
          marginStr,
          installmentCount: Number.isNaN(count) ? 0 : count,
          firstDueDate,
          note,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          const cid = res.data.contractId;
          await refreshData(cid);
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}; Sale Price >= $25,000.00 threshold).`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `Murabaha contract ${res.data.contract?.contractNumber ?? cid ?? ""} executed. Cost ${fmtAsset(res.data.costPriceMinor, "USD")} + Markup ${fmtAsset(res.data.marginMinor, "USD")} = ${fmtAsset(res.data.totalSalePriceMinor, "USD")} across ${installmentCount} installments (Journal ${res.data.journalEntryId ?? ""}).`,
            });
          }
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  const selectedCustomerDeposits = useMemo(() => {
    if (!selectedContract) return [];
    return data.depositAccounts.filter(
      (a) => a.partyId === selectedContract.partyId
    );
  }, [data.depositAccounts, selectedContract]);

  const effectiveRepayAccountId = useMemo(() => {
    if (selectedCustomerDeposits.some((a) => a.accountId === repayAccountId)) {
      return repayAccountId;
    }
    return selectedCustomerDeposits[0]?.accountId ?? "";
  }, [selectedCustomerDeposits, repayAccountId]);

  const effectiveRepayTellerId = useMemo(() => {
    if (
      data.openTellerSessions.some((s) => s.sessionId === repayTellerSessionId)
    ) {
      return repayTellerSessionId;
    }
    return data.openTellerSessions[0]?.sessionId ?? "";
  }, [data.openTellerSessions, repayTellerSessionId]);

  const effectiveIbraAccountId = useMemo(() => {
    if (selectedCustomerDeposits.some((a) => a.accountId === ibraAccountId)) {
      return ibraAccountId;
    }
    return selectedCustomerDeposits[0]?.accountId ?? "";
  }, [selectedCustomerDeposits, ibraAccountId]);

  const effectiveIbraTellerId = useMemo(() => {
    if (
      data.openTellerSessions.some((s) => s.sessionId === ibraTellerSessionId)
    ) {
      return ibraTellerSessionId;
    }
    return data.openTellerSessions[0]?.sessionId ?? "";
  }, [data.openTellerSessions, ibraTellerSessionId]);

  // Live Repayment preview (exact BigInt)
  const repaymentPreview = useMemo(() => {
    if (!selectedContract) return null;
    const amt = parseSafeDecimalMinor(repayAmountStr, 2);
    if (amt === null || amt <= 0n) return null;
    const remP = BigInt(selectedContract.outstandingPrincipalMinor);
    const remM = BigInt(selectedContract.outstandingDeferredMarginMinor);
    const remW = BigInt(selectedContract.outstandingTawidhMinor);
    const totalRem = remP + remM + remW;
    const overpayment = amt > totalRem ? amt - totalRem : 0n;
    return {
      amt,
      totalRem,
      overpayment,
      willClose: amt >= totalRem && totalRem > 0n,
    };
  }, [selectedContract, repayAmountStr]);

  // Live Early Settlement Ibra preview (exact BigInt)
  const ibraPreview = useMemo(() => {
    if (!selectedContract) return null;
    const rebate = parseSafeDecimalMinor(ibraRebateStr || "0.00", 2);
    if (rebate === null) return null;
    const remP = BigInt(selectedContract.outstandingPrincipalMinor);
    const remM = BigInt(selectedContract.outstandingDeferredMarginMinor);
    const unaccrued = BigInt(selectedContract.unaccruedMarginMinor);
    const remW = BigInt(selectedContract.outstandingTawidhMinor);
    const cap = unaccrued < remM ? unaccrued : remM;
    const exceedsCap = rebate > cap;
    const recognizedFinal = !exceedsCap ? unaccrued - rebate : 0n;
    const netMarginPayable = !exceedsCap ? remM - rebate : 0n;
    const netPayoff = !exceedsCap ? remP + netMarginPayable + remW : 0n;
    return {
      rebate,
      cap,
      exceedsCap,
      recognizedFinal,
      netMarginPayable,
      netPayoff,
    };
  }, [selectedContract, ibraRebateStr]);

  // Latest eligible non-reversed financial tx (strict LIFO target)
  const latestEligibleLifoTxId = useMemo(() => {
    const found = selectedTransactions.find(
      (t) =>
        (t.txType === "REPAYMENT" || t.txType === "EARLY_SETTLEMENT_IBRA") &&
        !t.reversed
    );
    return found?.txId ?? null;
  }, [selectedTransactions]);

  function handleRepayMurabaha(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await repayMurabahaContractAction({
          contractId: selectedContract.contractId,
          amountStr: repayAmountStr,
          paymentType: repayPaymentType,
          sourceAccountId:
            repayPaymentType === "DEPOSIT_AUTO"
              ? effectiveRepayAccountId
              : undefined,
          tellerSessionId:
            repayPaymentType === "TELLER" ? effectiveRepayTellerId : undefined,
          note: repayNote,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}).`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `Repayment ${res.data.txId ?? ""} posted (JE ${res.data.journalEntryId ?? ""}): Principal ${fmtAsset(res.data.allocatedPrincipalMinor, "USD")}, Margin ${fmtAsset(res.data.allocatedMarginMinor, "USD")}, Ta'widh ${fmtAsset(res.data.allocatedTawidhMinor, "USD")}, Overpayment Suspense ${fmtAsset(res.data.overpaymentSuspenseMinor, "USD")}. Status → ${res.data.contractStatus ?? "ACTIVE"}.`,
            });
          }
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleEarlySettleIbra(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await earlySettleMurabahaAction({
          contractId: selectedContract.contractId,
          ibraRebateStr,
          paymentType: ibraPaymentType,
          sourceAccountId:
            ibraPaymentType === "DEPOSIT_AUTO"
              ? effectiveIbraAccountId
              : undefined,
          tellerSessionId:
            ibraPaymentType === "TELLER" ? effectiveIbraTellerId : undefined,
          note: ibraNote,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}).`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `Early Settlement (${res.data.txId ?? ""}) closed contract as CLOSED_EARLY_IBRA (JE ${res.data.journalEntryId ?? ""}): Ibra Cancelled ${fmtAsset(res.data.ibraRebateMinor, "USD")}, Final Margin Recognized ${fmtAsset(res.data.recognizedFinalMarginMinor, "USD")}, Net Payoff ${fmtAsset(res.data.netPayoffMinor, "USD")}.`,
            });
          }
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleReverseTx(targetTxId: string) {
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await reverseMurabahaTxAction({
          contractId: selectedContract.contractId,
          targetTxId,
          reason: reversalReason,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}; Amount >= $5,000.00 threshold).`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `LIFO Reversal ${res.data.reversalTxId ?? ""} posted (Mirror JE ${res.data.mirrorJournalEntryId ?? ""}). Contract restored to ${res.data.contractStatus ?? "ACTIVE"}.`,
            });
          }
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  // Step 08C: Effective sub-ledger pickers for Overdue & Recovery
  const effectiveOverdueAccountId = useMemo(() => {
    if (
      selectedCustomerDeposits.some((a) => a.accountId === overdueAccountId)
    ) {
      return overdueAccountId;
    }
    return selectedCustomerDeposits[0]?.accountId ?? "";
  }, [selectedCustomerDeposits, overdueAccountId]);

  const effectiveOverdueTellerId = useMemo(() => {
    if (
      data.openTellerSessions.some(
        (s) => s.sessionId === overdueTellerSessionId
      )
    ) {
      return overdueTellerSessionId;
    }
    return data.openTellerSessions[0]?.sessionId ?? "";
  }, [data.openTellerSessions, overdueTellerSessionId]);

  const effectiveRecoveryAccountId = useMemo(() => {
    if (
      selectedCustomerDeposits.some((a) => a.accountId === recoveryAccountId)
    ) {
      return recoveryAccountId;
    }
    return selectedCustomerDeposits[0]?.accountId ?? "";
  }, [selectedCustomerDeposits, recoveryAccountId]);

  const effectiveRecoveryTellerId = useMemo(() => {
    if (
      data.openTellerSessions.some(
        (s) => s.sessionId === recoveryTellerSessionId
      )
    ) {
      return recoveryTellerSessionId;
    }
    return data.openTellerSessions[0]?.sessionId ?? "";
  }, [data.openTellerSessions, recoveryTellerSessionId]);

  const selectedContractParty = useMemo(() => {
    if (!selectedContract) return null;
    return (
      data.activeCustomers.find(
        (c) => c.partyId === selectedContract.partyId
      ) ?? null
    );
  }, [data.activeCustomers, selectedContract]);

  const selectedOverdueEvents = useMemo(
    () =>
      data.overdueEvents.filter(
        (ev) => !effectiveContractId || ev.contractId === effectiveContractId
      ),
    [data.overdueEvents, effectiveContractId]
  );

  function handleAccrueMargin(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await accrueMurabahaMarginAction({
          contractId: selectedContract.contractId,
          accrueNextUnaccrued,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          const delta = BigInt(res.data.accruedDeltaMinor || "0");
          if (delta === 0n) {
            setFeedback({
              tone: "success",
              message: `Idempotent no-op: no eligible unaccrued installments on ${selectedContract.contractNumber} as of ${data.businessDate}.`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `Accrued ${fmtAsset(res.data.accruedDeltaMinor, "USD")} across ${res.data.installmentsAccrued ?? 0} installment(s) on ${selectedContract.contractNumber} (DR Unearned Margin / CR Recognized Margin Income; JE ${res.data.journalEntryId ?? ""}).`,
            });
          }
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleApplyOverdue(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await applyMurabahaOverdueAction({
          contractId: selectedContract.contractId,
          policyMode: overduePolicyMode,
          amountStr: overdueAmountStr,
          paymentType: overduePaymentType,
          sourceAccountId:
            overduePaymentType === "DEPOSIT_AUTO"
              ? effectiveOverdueAccountId
              : undefined,
          tellerSessionId:
            overduePaymentType === "TELLER"
              ? effectiveOverdueTellerId
              : undefined,
          solvencyVerified: tazirSolvencyVerified,
          actualCostEvidenceRef:
            overduePolicyMode === "TAWIDH_RECOVERY"
              ? tawidhEvidenceRef
              : undefined,
          verifiedDirectCostStr:
            overduePolicyMode === "TAWIDH_RECOVERY"
              ? tawidhDirectCostStr
              : undefined,
          collectImmediately:
            overduePolicyMode === "TAWIDH_RECOVERY"
              ? tawidhCollectImmediately
              : true,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          setFeedback({
            tone: "success",
            message: `Overdue ${res.data.policyMode ?? overduePolicyMode} (${res.data.eventId ?? ""}) posted for ${fmtAsset(res.data.amountMinor, "USD")} -> Credit GL ${res.data.creditGlCode ?? ""} (JE ${res.data.journalEntryId ?? ""}).`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleProvisionPar() {
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await provisionMurabahaParAction({
          contractId: selectedContract.contractId,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          const delta = BigInt(res.data.deltaMinor || "0");
          const deltaLabel =
            delta === 0n
              ? "No GL delta required (idempotent)"
              : delta > 0n
                ? `Top-up +${fmtAsset(delta, "USD")} (JE ${res.data.journalEntryId ?? ""})`
                : `Release -${fmtAsset(-delta, "USD")} (JE ${res.data.journalEntryId ?? ""})`;
          setFeedback({
            tone: "success",
            message: `PAR Evaluation complete on ${selectedContract.contractNumber}: ${res.data.daysPastDue ?? 0} DPD -> ${res.data.parBucket ?? "CURRENT"} (${res.data.rateBps ?? 0} bps), Target Allowance ${fmtAsset(res.data.targetAllowanceMinor, "USD")}. ${deltaLabel}.`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleReschedule(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    const count = Number.parseInt(reschedCount, 10);
    startTransition(async () => {
      try {
        const res = await rescheduleMurabahaAction({
          contractId: selectedContract.contractId,
          newInstallmentCount: Number.isNaN(count) ? 0 : count,
          newFirstDueDate: reschedFirstDueDate,
          reason: reschedReason,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}). Switch to CHECKER and approve in Governance & COB.`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `Zero-Riba Reschedule #${res.data.rescheduleCount ?? 1} completed: ${res.data.supersededCount ?? 0} installment(s) superseded -> ${count} new installments preserving exact remaining Principal ${fmtAsset(res.data.remainingPrincipalMinor, "USD")} + Margin ${fmtAsset(res.data.remainingMarginMinor, "USD")} (Zero GL entry).`,
            });
          }
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleWriteOff(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await writeOffMurabahaAction({
          contractId: selectedContract.contractId,
          reason: writeOffReason,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              tone: "warning",
              message: `Staged for 4-Eyes Approval (Command ${res.data.commandId}). Switch to CHECKER and approve in Governance & COB.`,
            });
          } else {
            setFeedback({
              tone: "success",
              message: `Contract ${selectedContract.contractNumber} WRITTEN_OFF (JE ${res.data.journalEntryId ?? ""}): Principal ${fmtAsset(res.data.writtenOffPrincipalMinor, "USD")} (Allowance Used ${fmtAsset(res.data.allowanceUsedMinor, "USD")} + Shortfall Expense ${fmtAsset(res.data.shortfallExpenseMinor, "USD")}).`,
            });
          }
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  function handleRecoverWriteOff(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedContract) return;
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await recoverWriteOffMurabahaAction({
          contractId: selectedContract.contractId,
          recoveryAmountStr,
          paymentType: recoveryPaymentType,
          sourceAccountId:
            recoveryPaymentType === "DEPOSIT_AUTO"
              ? effectiveRecoveryAccountId
              : undefined,
          tellerSessionId:
            recoveryPaymentType === "TELLER"
              ? effectiveRecoveryTellerId
              : undefined,
          note: recoveryNote,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          await refreshData(selectedContract.contractId);
          setFeedback({
            tone: "success",
            message: `Post-Write-Off Recovery ${res.data.txId ?? ""} posted for ${fmtAsset(res.data.recoveryAmountMinor, "USD")} (JE ${res.data.journalEntryId ?? ""}). Cumulative Recovered ${fmtAsset(res.data.totalRecoveredPrincipalMinor, "USD")} · Status -> ${res.data.contractStatus ?? "WRITTEN_OFF"}.`,
          });
        } else {
          setFeedback({ tone: "error", code: res.code, message: res.message });
        }
      } catch (err) {
        setFeedback({
          tone: "error",
          code: "TRANSPORT_ERROR",
          message: `Network/server error — refresh before retrying to avoid duplicate submission. (${err instanceof Error ? err.message : String(err)})`,
        });
      } finally {
        inFlightRef.current = false;
      }
    });
  }

  const cb = data.controlBalances;
  const lb = data.lifecycleBalances;
  const activeContractsCount = data.contracts.filter(
    (c) => c.status === "ACTIVE"
  ).length;

  const activeMurabahaStages: StatusStage[] = selectedContract
    ? selectedContract.status === "WRITTEN_OFF"
      ? [
          { id: "ORIG", label: "Originated", state: "completed" },
          { id: "ACTIVE", label: "Active", state: "completed" },
          { id: "WRITTEN_OFF", label: "Written Off", state: "danger" },
        ]
      : [
          { id: "ORIG", label: "Originated", state: "completed" },
          {
            id: "ACTIVE",
            label: "Active",
            state: selectedContract.status === "ACTIVE" ? "active" : "completed",
          },
          {
            id: "CLOSED",
            label:
              selectedContract.status === "CLOSED_EARLY_IBRA"
                ? "Closed (Ibra)"
                : selectedContract.status === "WRITTEN_OFF_RECOVERED"
                  ? "Recovered"
                  : "Closed Paid",
            state:
              selectedContract.status === "ACTIVE" ? "upcoming" : "active",
          },
        ]
    : [
        { id: "ORIG", label: "Origination", state: "active" },
        { id: "ACTIVE", label: "Repayment", state: "upcoming" },
        { id: "CLOSED", label: "Settlement", state: "upcoming" },
      ];

  const TAB_LABELS: Readonly<Record<ContractsTab, string>> = {
    murabaha_overview: "Overview",
    murabaha_portfolio: "Contracts",
    murabaha_origination: "Origination",
    murabaha_repayment: "Repayment",
    murabaha_ibra_reversal: "Ibra'",
    murabaha_accruals_overdue: "Accruals",
    murabaha_par_recovery: "PAR",
    murabaha_sharia: "Sharia & Fatwa",
    salam_overview: "Overview",
    salam_advance_delivery: "Advance & Delivery",
    salam_lifecycle: "Spot Sales & Default",
    salam_sharia: "Sharia & Fatwa",
  };

  const isMurabahaOperationalTab =
    activeTab === "murabaha_repayment" ||
    activeTab === "murabaha_ibra_reversal" ||
    activeTab === "murabaha_accruals_overdue" ||
    activeTab === "murabaha_par_recovery";

  const unearnedMarginBig = BigInt(cb.unearnedMarginMinor || "0");
  const recognizedMarginBig = BigInt(cb.recognizedMarginMinor || "0");
  const totalMarginPoolBig = unearnedMarginBig + recognizedMarginBig;
  const recognizedMarginPct =
    totalMarginPoolBig > 0n
      ? Number((recognizedMarginBig * 1000n) / totalMarginPoolBig) / 10
      : 0;

  const kolSummary = [1, 2, 3, 4, 5].map((kolLevel) => {
    const matching = data.contracts.filter(
      (c) => getOjkKolektibilitas(c.daysPastDue).kol === kolLevel
    );
    const meta = getOjkKolektibilitas(
      kolLevel === 1 ? 0 : kolLevel === 2 ? 30 : kolLevel === 3 ? 100 : kolLevel === 4 ? 150 : 200
    );
    return { ...meta, count: matching.length };
  });

  const recentMurabahaTx = [...data.transactions]
    .sort((a, b) => (b.seqNo ?? 0) - (a.seqNo ?? 0))
    .slice(0, 5);

  const sb = data.salamControlBalances;
  const spb = data.salamPartBBalances;
  const salamBridgeUsd = BigInt(sb.multiAssetBridgeUsdMinor || "0");
  const salamBridgeSpec = BigInt(sb.multiAssetBridgeSpecMinor || "0");
  const salamBridgeIsZero = salamBridgeUsd === 0n && salamBridgeSpec === 0n;

  return (
    <div className="min-h-screen bg-[#f8f9fa] pb-12">
      {/* Control Panel */}
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          {
            label:
              mode === "murabaha"
                ? "Murabaha"
                : mode === "salam"
                  ? "Salam"
                  : "Contracts",
          },
          { label: TAB_LABELS[activeTab] },
        ]}
        primaryActionLabel={
          mode === "salam"
            ? activeTab === "salam_advance_delivery"
              ? "Back to Overview"
              : "New Salam Advance"
            : activeTab === "murabaha_origination"
              ? "Back to Contracts"
              : "New Murabaha"
        }
        onPrimaryAction={() => {
          if (mode === "salam") {
            setActiveTab(
              activeTab === "salam_advance_delivery"
                ? "salam_overview"
                : "salam_advance_delivery"
            );
          } else {
            setActiveTab(
              activeTab === "murabaha_origination"
                ? "murabaha_portfolio"
                : "murabaha_origination"
            );
          }
        }}
      />

      {mode !== "salam" && isMurabahaOperationalTab && selectedContract && (
        <StatusBarChevron
          stages={activeMurabahaStages}
          actions={
            <div className="flex items-center gap-2 text-xs">
              <span className="font-mono font-bold text-[#0f172a]">
                {selectedContract.contractNumber}
              </span>
              <StatusBadge status={selectedContract.status} />
              <AssetUnitBadge assetCode="USD" />
            </div>
          }
        />
      )}

      <div className="mx-auto max-w-[1440px] space-y-4 px-4 py-4 sm:px-6">
        {/* Partial Load Error Banner (R4-11) */}
        {data.partialLoadErrors && data.partialLoadErrors.length > 0 && (
          <div
            data-testid="contracts-partial-load-warning"
            role="alert"
            className="flex items-start gap-2.5 rounded-lg border border-[rgba(245,158,11,0.4)] bg-[rgba(245,158,11,0.1)] px-4 py-2.5 text-xs text-[#9a6b01]"
          >
            <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
            <div className="min-w-0 flex-1 space-y-1 leading-relaxed">
              <div className="font-semibold">
                Partial data load warning — some sub-queries failed. Do NOT treat
                missing or $0.00 figures as authoritative until refreshed.
              </div>
              <ul className="list-disc pl-4 font-mono">
                {data.partialLoadErrors.map((err, idx) => (
                  <li key={idx} className="break-words">
                    {err}
                  </li>
                ))}
              </ul>
            </div>
          </div>
        )}

        {/* Feedback Banner */}
        {feedback && (
          <div
            data-testid="contracts-feedback"
            role="status"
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
            <div className="min-w-0 flex-1 break-words font-mono text-xs leading-relaxed">
              {feedback.code && (
                <strong className="mr-1.5">[{feedback.code}]</strong>
              )}
              <span>{feedback.message}</span>
            </div>
          </div>
        )}

        {/* Workbench Tab Switcher (mobile/tablet only; desktop uses Odoo 19 top bar sub-menus) */}
        <div className="flex flex-wrap gap-1 rounded-t-lg border-b border-[#dee2e6] bg-white px-2 pt-1.5 lg:hidden">
        {showMurabahaTabs && (<>
        <button
          id="tab-murabaha-overview"
          type="button"
          onClick={() => setActiveTab("murabaha_overview")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_overview"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <LayoutDashboard className="h-3.5 w-3.5" />
          <span>Overview</span>
        </button>

        <button
          id="tab-murabaha-portfolio"
          type="button"
          onClick={() => setActiveTab("murabaha_portfolio")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_portfolio"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <ClipboardCheck className="h-3.5 w-3.5" />
          <span>Contracts ({data.contracts.length})</span>
        </button>

        <button
          id="tab-murabaha-origination"
          type="button"
          onClick={() => setActiveTab("murabaha_origination")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_origination"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <Scale className="h-3.5 w-3.5" />
          <span>Origination</span>
        </button>

        <button
          id="tab-murabaha-repayment"
          type="button"
          onClick={() => setActiveTab("murabaha_repayment")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_repayment"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <ArrowDownUp className="h-3.5 w-3.5" />
          <span>Repayment</span>
        </button>

        <button
          id="tab-murabaha-ibra-reversal"
          type="button"
          onClick={() => setActiveTab("murabaha_ibra_reversal")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_ibra_reversal"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <RotateCcw className="h-3.5 w-3.5" />
          <span>Ibra&apos;</span>
        </button>

        <button
          id="tab-murabaha-accruals-overdue"
          type="button"
          onClick={() => setActiveTab("murabaha_accruals_overdue")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_accruals_overdue"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <Clock className="h-3.5 w-3.5" />
          <span>Accruals</span>
        </button>

        <button
          id="tab-murabaha-par-recovery"
          type="button"
          onClick={() => setActiveTab("murabaha_par_recovery")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_par_recovery"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <TrendingDown className="h-3.5 w-3.5" />
          <span>PAR</span>
        </button>

        <button
          id="tab-murabaha-sharia"
          type="button"
          onClick={() => setActiveTab("murabaha_sharia")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "murabaha_sharia"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <ShieldCheck className="h-3.5 w-3.5" />
          <span>Sharia &amp; Fatwa</span>
        </button>

        </>)}

        {showSalamTabs && (<>
        <button
          id="tab-salam-overview"
          type="button"
          onClick={() => setActiveTab("salam_overview")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "salam_overview"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <LayoutDashboard className="h-3.5 w-3.5" />
          <span>Overview</span>
        </button>

        <button
          id="tab-salam-advance-delivery"
          type="button"
          onClick={() => setActiveTab("salam_advance_delivery")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "salam_advance_delivery"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <Sprout className="h-3.5 w-3.5" />
          <span>Advance &amp; Delivery ({data.salamContracts.length})</span>
        </button>

        <button
          id="tab-salam-lifecycle"
          type="button"
          onClick={() => setActiveTab("salam_lifecycle")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "salam_lifecycle"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <Store className="h-3.5 w-3.5" />
          <span>Spot Sales &amp; Default ({data.salamSpotSales.length})</span>
        </button>

        <button
          id="tab-salam-sharia"
          type="button"
          onClick={() => setActiveTab("salam_sharia")}
          className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-semibold transition-colors ${
            activeTab === "salam_sharia"
              ? "bg-[#0F4C3A] text-white"
              : "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
          }`}
        >
          <ShieldCheck className="h-3.5 w-3.5" />
          <span>Sharia &amp; Fatwa</span>
        </button>

        </>)}

        {/* @SLOT:CONTRACTS_TABS */}
      </div>

      {/* MURABAHA OVERVIEW LANDING TAB (KPIs & Reports Live Here Exclusively) */}
      {activeTab === "murabaha_overview" && (
        <div className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Owned Inventory ({cb.inventoryGlCode || "1410"})</span>
                <Package className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div
                  data-testid="mrb-gl-1410"
                  className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular"
                >
                  {fmtAsset(cb.inventoryMinor, "USD")}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 font-mono text-[11px] text-[#5b646c]">
                {data.inventoryLots.filter((l) => l.status === "AVAILABLE").length} available lot(s) in {data.officeId}
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Principal Receivable ({cb.receivableControlGlCode || "1210"})</span>
                <FileSpreadsheet className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div
                  data-testid="mrb-gl-1210"
                  className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular"
                >
                  {fmtAsset(cb.receivableControlMinor, "USD")}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 font-mono text-[11px] text-[#5b646c]">
                {activeContractsCount} active of {data.contracts.length} total contract(s)
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Deferred Margin Recv ({cb.deferredMarginRecvGlCode || "1215"})</span>
                <Calendar className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div
                  data-testid="mrb-gl-1215"
                  className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular"
                >
                  {fmtAsset(cb.deferredMarginRecvMinor, "USD")}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 font-mono text-[11px] text-[#5b646c]">
                Overpay Susp ({data.overpaymentSuspenseGlCode || "2140"}):{" "}
                <strong
                  data-testid="mrb-gl-2140"
                  className={
                    BigInt(data.overpaymentSuspenseMinor || "0") > 0n
                      ? "text-[#9a6b01] mizan-tabular"
                      : "text-[#0f172a] mizan-tabular"
                  }
                >
                  {fmtAsset(data.overpaymentSuspenseMinor, "USD")}
                </strong>
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Unearned Margin ({cb.unearnedMarginGlCode || "2310"})</span>
                <ShieldCheck className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div
                  data-testid="mrb-gl-2310"
                  className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular"
                >
                  {fmtAsset(cb.unearnedMarginMinor, "USD")}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 font-mono text-[11px] text-[#5b646c]">
                Recognized ({cb.recognizedMarginGlCode || "4110"}):{" "}
                <strong data-testid="mrb-gl-4110" className="text-[#0f4c3a] mizan-tabular">
                  {fmtAsset(cb.recognizedMarginMinor, "USD")}
                </strong>
              </div>
            </div>
          </div>

          {/* 2-Column Executive Report + Quick Actions */}
          <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
              <div className="flex items-center justify-between gap-2 border-b border-[#e9ecef] pb-3">
                <div>
                  <h2 className="text-sm font-bold text-[#0f172a]">
                    Portfolio &amp; Margin Recognition
                  </h2>
                  <p className="text-xs text-[#5b646c]">
                    Live amortization progress &amp; OJK Kolektibilitas distribution ({data.officeId})
                  </p>
                </div>
                <span className="rounded-full border border-[#b2dfdb] bg-[#e6f4f1] px-2.5 py-0.5 font-mono text-[11px] font-semibold text-[#0a5c56] mizan-tabular">
                  {recognizedMarginPct.toFixed(1)}% Recognized
                </span>
              </div>

              <div className="mt-4 space-y-2">
                <div className="flex items-center justify-between text-xs">
                  <span className="font-medium text-[#495057]">
                    Recognized Margin ({cb.recognizedMarginGlCode || "4110"}) vs Unearned ({cb.unearnedMarginGlCode || "2310"})
                  </span>
                  <span className="font-mono text-xs font-semibold text-[#0f172a] mizan-tabular">
                    {fmtAsset(cb.recognizedMarginMinor, "USD")} / {fmtAsset(totalMarginPoolBig, "USD")}
                  </span>
                </div>
                <div className="h-2.5 w-full overflow-hidden rounded-full bg-[#e9ecef]">
                  <div
                    className="h-full rounded-full bg-[#0f4c3a] transition-all"
                    style={{ width: `${Math.min(100, Math.max(0, recognizedMarginPct))}%` }}
                  />
                </div>
              </div>

              <div className="mt-5">
                <div className="mb-2 text-[11px] font-semibold uppercase tracking-wide text-[#5b646c]">
                  OJK Kolektibilitas Snapshot (Contracts by DPD)
                </div>
                <div className="grid grid-cols-2 gap-2 sm:grid-cols-5">
                  {kolSummary.map((k) => (
                    <div
                      key={k.kol}
                      className={`rounded-md border px-2.5 py-2 ${
                        k.count > 0
                          ? k.tone === "success"
                            ? "border-[#008818]/30 bg-[#008818]/5"
                            : k.tone === "warning"
                              ? "border-[#8a5a00]/30 bg-[#faf4e6]"
                              : "border-[#cb2f2f]/30 bg-[#cb2f2f]/5"
                          : "border-[#e9ecef] bg-[#f8f9fa]"
                      }`}
                    >
                      <div className="font-mono text-[10.5px] font-bold text-[#0f172a]">
                        Kol {k.kol}
                      </div>
                      <div className="mt-0.5 font-mono text-lg font-bold leading-tight text-[#0f172a] mizan-tabular">
                        {k.count}
                      </div>
                      <div className="text-[10px] text-[#5b646c]">
                        PPKA {k.ppkaRate}
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              <div className="mt-4 grid grid-cols-2 gap-3 border-t border-[#e9ecef] pt-3 text-xs sm:grid-cols-3">
                <div>
                  <div className="text-[#5b646c]">Loss Allowance ({cb.lossAllowanceGlCode || "1310"})</div>
                  <div className="mt-0.5 font-mono font-bold text-[#0f172a] mizan-tabular">
                    {fmtAsset(cb.lossAllowanceMinor, "USD")}
                  </div>
                </div>
                <div>
                  <div className="text-[#5b646c]">Charity Ta&apos;zir ({cb.charityTazirGlCode || "2410"})</div>
                  <div className="mt-0.5 font-mono font-bold text-[#0f172a] mizan-tabular">
                    {fmtAsset(cb.charityTazirMinor, "USD")}
                  </div>
                </div>
                <div>
                  <div className="text-[#5b646c]">Closed Contracts</div>
                  <div className="mt-0.5 font-mono font-bold text-[#0f172a] mizan-tabular">
                    {data.contracts.length - activeContractsCount}
                  </div>
                </div>
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
              <div className="border-b border-[#e9ecef] pb-3">
                <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                <p className="text-xs text-[#5b646c]">
                  Jump directly to a Murabaha workflow or regulatory reference
                </p>
              </div>
              <div className="mt-3 grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-1">
                {[
                  {
                    tab: "murabaha_portfolio" as ContractsTab,
                    title: "Contracts Register",
                    desc: `Inspect ${data.contracts.length} contract(s) & full ledger`,
                    icon: ClipboardCheck,
                  },
                  {
                    tab: "murabaha_origination" as ContractsTab,
                    title: "New Murabaha Origination",
                    desc: "Execute sale from owned inventory lot",
                    icon: Scale,
                  },
                  {
                    tab: "murabaha_repayment" as ContractsTab,
                    title: "Post Repayment",
                    desc: "Waterfall allocation & margin accrual",
                    icon: ArrowDownUp,
                  },
                  {
                    tab: "murabaha_sharia" as ContractsTab,
                    title: "Sharia & Fatwa Reference",
                    desc: "PSAK 402, DSN-MUI, 5-stage pipeline & PPKA",
                    icon: BookOpen,
                  },
                ].map((action) => {
                  const Icon = action.icon;
                  return (
                    <button
                      key={action.tab}
                      type="button"
                      onClick={() => setActiveTab(action.tab)}
                      className="group flex items-center justify-between gap-3 rounded-lg border border-[#dee2e6] bg-[#f8f9fa] px-3.5 py-2.5 text-left transition-colors hover:border-[#0f4c3a]/40 hover:bg-[#e6f4f1]/60"
                    >
                      <div className="flex min-w-0 items-center gap-3">
                        <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md border border-[#dee2e6] bg-white text-[#0f4c3a] group-hover:border-[#0f4c3a]/30">
                          <Icon className="h-4 w-4" aria-hidden="true" />
                        </span>
                        <div className="min-w-0">
                          <div className="truncate text-xs font-bold text-[#0f172a]">
                            {action.title}
                          </div>
                          <div className="truncate text-[11px] text-[#5b646c]">
                            {action.desc}
                          </div>
                        </div>
                      </div>
                      <ArrowRight className="h-3.5 w-3.5 shrink-0 text-[#868e96] transition-transform group-hover:translate-x-0.5 group-hover:text-[#0f4c3a]" />
                    </button>
                  );
                })}
              </div>
            </div>
          </div>

          {/* Compact Recent Activity */}
          <div className="rounded-lg border border-[#dee2e6] bg-white">
            <div className="flex items-center justify-between border-b border-[#e9ecef] px-5 py-3">
              <div>
                <h2 className="text-sm font-bold text-[#0f172a]">Recent Murabaha Activity</h2>
                <p className="text-xs text-[#5b646c]">
                  Latest {recentMurabahaTx.length} posted transaction(s)
                </p>
              </div>
              <button
                type="button"
                onClick={() => setActiveTab("murabaha_portfolio")}
                className="text-xs font-semibold text-[#0f4c3a] hover:underline"
              >
                View all contracts →
              </button>
            </div>
            {recentMurabahaTx.length === 0 ? (
              <div className="px-5 py-6 text-center text-xs text-[#5b646c]">
                No Murabaha transactions recorded in {data.officeId} yet.
              </div>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase tracking-wide text-[#5b646c]">
                    <tr>
                      <th className="px-4 py-2">Date</th>
                      <th className="px-4 py-2">Type</th>
                      <th className="px-4 py-2">Journal</th>
                      <th className="px-4 py-2 text-right">Amount</th>
                      <th className="px-4 py-2 text-right">Principal</th>
                      <th className="px-4 py-2 text-right">Margin</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#f1f3f5]">
                    {recentMurabahaTx.map((tx) => (
                      <tr key={tx.txId} className="hover:bg-[#f8f9fa]">
                        <td className="px-4 py-2 font-mono text-[#495057]">
                          {tx.businessDate}
                        </td>
                        <td className="px-4 py-2">
                          <span className="rounded border border-[#dee2e6] bg-[#f8f9fa] px-1.5 py-0.5 font-mono text-[10.5px] font-semibold text-[#212529]">
                            {tx.txType}
                          </span>
                        </td>
                        <td className="px-4 py-2 font-mono text-[11px] text-[#5b646c]">
                          {tx.journalEntryId}
                        </td>
                        <td className="px-4 py-2 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                          {fmtAsset(tx.totalAmountMinor, "USD")}
                        </td>
                        <td className="px-4 py-2 text-right font-mono text-[#495057] mizan-tabular">
                          {fmtAsset(tx.principalPortionMinor, "USD")}
                        </td>
                        <td className="px-4 py-2 text-right font-mono text-[#0f4c3a] mizan-tabular">
                          {fmtAsset(tx.marginPortionMinor, "USD")}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      )}

      {/* DEDICATED MURABAHA SHARIA & FATWA REFERENCE TAB (Zero KPI Clutter) */}
      {activeTab === "murabaha_sharia" && (
        <div className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[#0f4c3a]/25 bg-[#e6f4f1] px-5 py-3.5">
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <ShieldCheck className="h-4 w-4 text-[#0f4c3a]" />
                <h2 className="text-sm font-bold text-[#0f172a]">
                  Murabaha · PSAK 402 (eks 102) · AAOIFI FAS 2 / FAS 28
                </h2>
              </div>
              <p className="mt-1 font-mono text-[11px] text-[#334155]">
                Regime={data.murabahaAccountingRegime} · Day-0 Income=FORBIDDEN · Qabd Owned Inventory Lock=ENFORCED
              </p>
            </div>
            <span className="rounded-md border border-[#0f4c3a]/30 bg-white px-3 py-1 font-mono text-[11px] font-bold text-[#0f4c3a]">
              4-EYES THRESHOLD: $25,000.00
            </span>
          </div>

          {/* Card 1: DSN-MUI Fatwa Matrix */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5">
            <h3 className="text-sm font-bold text-[#0f172a]">
              DSN-MUI Fatwa Governance Matrix
            </h3>
            <p className="mt-0.5 text-xs text-[#5b646c]">
              Binding Indonesian Sharia rulings enforced by the Murabaha engine
            </p>
            <div className="mt-3 grid grid-cols-1 gap-2.5 sm:grid-cols-2 lg:grid-cols-3">
              {[
                {
                  code: "DSN-MUI 04/2000",
                  title: "Murabaha Core",
                  rule: "Bank must disclose acquisition cost & agreed margin transparently; no compounding mark-up on late installments.",
                },
                {
                  code: "DSN-MUI 111/2017",
                  title: "Wakalah & Qabd",
                  rule: "Bank must acquire constructive or physical ownership (Qabd) before signing the Murabaha sale contract.",
                },
                {
                  code: "DSN-MUI 17/2000",
                  title: "Ta'zir (Late Penalty)",
                  rule: "Disciplinary penalty on capable defaulters is strictly routed to Dana Kebajikan (Charity), never Bank revenue.",
                },
                {
                  code: "DSN-MUI 23/2002",
                  title: "Ibra' (Early Settlement Rebate)",
                  rule: "Rebate for early settlement is granted at the bank's unilateral discretion and cannot be stipulated in the akad.",
                },
                {
                  code: "DSN-MUI 43/2004",
                  title: "Ta'widh (Actual Loss Recovery)",
                  rule: "Covers only verified, actual administrative/collection costs caused by willful default — never opportunity cost.",
                },
              ].map((fatwa) => (
                <div
                  key={fatwa.code}
                  className="rounded-lg border border-[#e9ecef] bg-[#f8f9fa] p-3.5"
                >
                  <span className="inline-block rounded border border-[#b2dfdb] bg-[#e6f4f1] px-2 py-0.5 font-mono text-[10.5px] font-bold text-[#0a5c56]">
                    {fatwa.code}
                  </span>
                  <div className="mt-1.5 text-xs font-bold text-[#0f172a]">
                    {fatwa.title}
                  </div>
                  <p className="mt-1 text-[11.5px] leading-relaxed text-[#495057]">
                    {fatwa.rule}
                  </p>
                </div>
              ))}
            </div>
          </div>

          {/* Card 2: 5-Stage Authentic BUS Pipeline */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5">
            <h3 className="text-sm font-bold text-[#0f172a]">
              5-Stage Indonesian Islamic Bank (BUS) Financing Pipeline
            </h3>
            <p className="mt-0.5 text-xs text-[#5b646c]">
              Segregation of Duties across origination, credit risk, approval committee, legal execution, and CBS disbursement
            </p>
            <div className="mt-3 grid grid-cols-1 gap-2.5 sm:grid-cols-5">
              {[
                { step: "1", name: "AO Origination", role: "Account Officer", note: "Customer KYC, procurement spec & purchase request" },
                { step: "2", name: "Risk 5C & SLIK OJK", role: "Risk Analyst", note: "5C assessment, SLIK OJK check & single obligor limit" },
                { step: "3", name: "Komite Pembiayaan", role: "BWMP Approver", note: "4-Eyes approval gated by branch BWMP authority tier" },
                { step: "4", name: "ADK Legal & BAST Qabd", role: "Legal / Custody", note: "GRN ownership verification & Murabaha akad signing" },
                { step: "5", name: "BO/CBS Droping", role: "Back Office", note: "Atomic GL posting, schedule creation & deferred margin" },
              ].map((s) => (
                <div
                  key={s.step}
                  className="rounded-lg border border-[#dee2e6] bg-[#f8f9fa] p-3"
                >
                  <div className="flex items-center gap-2">
                    <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-[#0f4c3a] font-mono text-[10px] font-bold text-white">
                      {s.step}
                    </span>
                    <span className="text-xs font-bold text-[#0f172a] leading-tight">
                      {s.name}
                    </span>
                  </div>
                  <div className="mt-1.5 font-mono text-[10px] font-semibold uppercase text-[#0a5c56]">
                    {s.role}
                  </div>
                  <p className="mt-1 text-[11px] leading-snug text-[#495057]">
                    {s.note}
                  </p>
                </div>
              ))}
            </div>
          </div>

          {/* Card 3: OJK Kol 1-5 Table + GL Account Map */}
          <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-6">
              <h3 className="text-sm font-bold text-[#0f172a]">
                OJK Kolektibilitas &amp; PPKA Matrix (POJK 2/2022)
              </h3>
              <p className="mt-0.5 text-xs text-[#5b646c]">
                Regulatory asset-quality classification &amp; minimum provision rates
              </p>
              <div className="mt-3 overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                    <tr>
                      <th className="px-3 py-2">Grade</th>
                      <th className="px-3 py-2">DPD Range</th>
                      <th className="px-3 py-2 text-right">PPKA Rate</th>
                      <th className="px-3 py-2 text-right">Status</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#f1f3f5]">
                    {[
                      { grade: "Kol 1 · Lancar", dpd: "0 DPD", rate: "1%", npf: false },
                      { grade: "Kol 2 · DPK", dpd: "1–90 DPD", rate: "5%", npf: false },
                      { grade: "Kol 3 · Kurang Lancar", dpd: "91–120 DPD", rate: "15%", npf: true },
                      { grade: "Kol 4 · Diragukan", dpd: "121–180 DPD", rate: "50%", npf: true },
                      { grade: "Kol 5 · Macet", dpd: "> 180 DPD", rate: "100%", npf: true },
                    ].map((row) => (
                      <tr key={row.grade}>
                        <td className="px-3 py-2 font-medium text-[#0f172a]">{row.grade}</td>
                        <td className="px-3 py-2 font-mono text-[#495057]">{row.dpd}</td>
                        <td className="px-3 py-2 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">{row.rate}</td>
                        <td className="px-3 py-2 text-right">
                          <span className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${row.npf ? "bg-[#cb2f2f]/10 text-[#cb2f2f]" : "bg-[#008818]/10 text-[#008818]"}`}>
                            {row.npf ? "NPF" : "Performing"}
                          </span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-6">
              <h3 className="text-sm font-bold text-[#0f172a]">
                Murabaha GL Account Map (PSAK 402)
              </h3>
              <p className="mt-0.5 text-xs text-[#5b646c]">
                Dynamic product-to-GL bindings resolved from MRB-RETAIL-01
              </p>
              <div className="mt-3 overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                    <tr>
                      <th className="px-3 py-2">GL Code</th>
                      <th className="px-3 py-2">Account Role</th>
                      <th className="px-3 py-2">Category</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#f1f3f5]">
                    {[
                      { code: cb.inventoryGlCode || "1410", role: "Bank-Owned Murabaha Inventory (Qabd)", cat: "Asset" },
                      { code: cb.receivableControlGlCode || "1210", role: "Murabaha Principal Receivable", cat: "Asset" },
                      { code: cb.deferredMarginRecvGlCode || "1215", role: "Deferred Margin Receivable", cat: "Asset" },
                      { code: cb.lossAllowanceGlCode || "1310", role: "Allowance for Impairment (CKPN/PPKA)", cat: "Contra-Asset" },
                      { code: data.overpaymentSuspenseGlCode || "2140", role: "Overpayment Suspense Liability", cat: "Liability" },
                      { code: cb.unearnedMarginGlCode || "2310", role: "Unearned Deferred Margin", cat: "Contra / Liability" },
                      { code: cb.charityTazirGlCode || "2410", role: "Dana Kebajikan (Ta'zir Charity Fund)", cat: "Charity Fund" },
                      { code: cb.recognizedMarginGlCode || "4110", role: "Recognized Murabaha Margin Income", cat: "Income" },
                    ].map((g) => (
                      <tr key={g.code}>
                        <td className="px-3 py-2 font-mono font-bold text-[#0f4c3a]">{g.code}</td>
                        <td className="px-3 py-2 text-[#212529]">{g.role}</td>
                        <td className="px-3 py-2 font-mono text-[10.5px] text-[#5b646c]">{g.cat}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* SALAM OVERVIEW LANDING TAB (KPIs & Summary Live Here Exclusively) */}
      {activeTab === "salam_overview" && (
        <div className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-5">
            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Salam Advance ({sb.salamAdvanceGlCode || "1220"})</span>
                <Sprout className="h-3.5 w-3.5 text-[#0a5c56]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div data-testid="slm-gl-1220" className="font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                  {fmtAsset(sb.salamAdvanceMinor, "USD")}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 font-mono text-[10.5px] text-[#5b646c]">
                Outstanding Ra&apos;sul Mal
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Salam Stock ({sb.salamInventoryGlCode || "1420"})</span>
                <Package className="h-3.5 w-3.5 text-[#0f4c3a]" />
              </div>
              <div className="mt-1.5 flex items-baseline justify-between gap-2">
                <div data-testid="slm-gl-1420" className="font-mono text-lg font-bold text-[#0f4c3a] mizan-tabular">
                  {fmtAsset(sb.salamInventoryMinor, "USD")}
                </div>
                <AssetUnitBadge assetCode="USD" />
              </div>
              <div className="mt-1 font-mono text-[10.5px] text-[#5b646c]">
                Delivered warehouse lots
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Spec Control ({sb.specControlGlCode || "1225"})</span>
                <ClipboardCheck className="h-3.5 w-3.5 text-[#0a5c56]" />
              </div>
              <div data-testid="slm-gl-1225" className="mt-1.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                {fmtAsset(sb.specControlMinor, "SPEC_UNIT")}
              </div>
              <div className="mt-1 font-mono text-[10.5px] text-[#5b646c]">
                Undelivered SPEC_UNIT
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Spec Memo ({sb.specMemoGlCode || "9210"})</span>
                <Store className="h-3.5 w-3.5 text-[#0a5c56]" />
              </div>
              <div data-testid="slm-gl-9210" className="mt-1.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                {fmtAsset(sb.specMemoMinor, "SPEC_UNIT")}
              </div>
              <div className="mt-1 font-mono text-[10.5px] text-[#5b646c]">
                Off-balance contra memo
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
              <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                <span>Bridge ({sb.multiAssetBridgeGlCode || "1910"})</span>
                {salamBridgeIsZero ? (
                  <ShieldCheck className="h-3.5 w-3.5 text-[#008818]" />
                ) : (
                  <ShieldAlert className="h-3.5 w-3.5 text-[#cb2f2f]" />
                )}
              </div>
              <div
                data-testid="slm-gl-1910"
                className={`mt-1.5 font-mono text-lg font-bold mizan-tabular ${
                  salamBridgeIsZero ? "text-[#008818]" : "text-[#cb2f2f]"
                }`}
              >
                {fmtAsset(salamBridgeUsd, "USD")}
              </div>
              <div className="mt-1 font-mono text-[10.5px] text-[#5b646c]">
                {salamBridgeIsZero ? "ZERO bridge stranding" : `SPEC: ${fmtAsset(salamBridgeSpec, "SPEC_UNIT")}`}
              </div>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
              <h2 className="text-sm font-bold text-[#0f172a]">
                Salam Portfolio &amp; Spot P&amp;L Summary
              </h2>
              <p className="mt-0.5 text-xs text-[#5b646c]">
                Batu Highland Agro Desk · Live PSAK 403 summary
              </p>
              <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-4">
                <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                  <div className="text-[11px] text-[#5b646c]">Contracts</div>
                  <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                    {data.salamContracts.length}
                  </div>
                </div>
                <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                  <div className="text-[11px] text-[#5b646c]">Deliveries</div>
                  <div className="mt-0.5 font-mono text-lg font-bold text-[#0f172a] mizan-tabular">
                    {data.salamDeliveries.length}
                  </div>
                </div>
                <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                  <div className="text-[11px] text-[#5b646c]">Trading Gain ({spb.tradingGainGlCode || "4120"})</div>
                  <div className="mt-0.5 font-mono text-sm font-bold text-[#0f4c3a] mizan-tabular">
                    {fmtAsset(spb.tradingGainMinor, "USD")}
                  </div>
                </div>
                <div className="rounded-md border border-[#e9ecef] bg-[#f8f9fa] p-3">
                  <div className="text-[11px] text-[#5b646c]">Operating Loss ({spb.operatingLossGlCode || "5230"})</div>
                  <div className="mt-0.5 font-mono text-sm font-bold text-[#cb2f2f] mizan-tabular">
                    {fmtAsset(spb.operatingLossMinor, "USD")}
                  </div>
                </div>
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
              <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
              <div className="mt-3 space-y-2">
                {[
                  {
                    tab: "salam_advance_delivery" as ContractsTab,
                    title: "Advance & Delivery",
                    desc: "Issue upfront Ra'sul Mal or record delivery",
                    icon: Sprout,
                  },
                  {
                    tab: "salam_lifecycle" as ContractsTab,
                    title: "Spot Sales & Default",
                    desc: `${data.salamSpotSales.length} spot sale(s), extensions & defaults`,
                    icon: Store,
                  },
                  {
                    tab: "salam_sharia" as ContractsTab,
                    title: "Sharia & Fatwa Reference",
                    desc: "PSAK 403, DSN-MUI 05/2000 & Parallel Salam",
                    icon: BookOpen,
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

          {/* Salam Contracts Register */}
          <div className="rounded-lg border border-[#dee2e6] bg-white">
            <div className="border-b border-[#e9ecef] px-5 py-3">
              <h2 className="text-sm font-bold text-[#0f172a]">Salam Contracts Register</h2>
            </div>
            {data.salamContracts.length === 0 ? (
              <div className="px-5 py-6 text-center text-xs text-[#5b646c]">
                No Salam contracts in {data.officeId}.
              </div>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                    <tr>
                      <th className="px-4 py-2">Contract #</th>
                      <th className="px-4 py-2">Item</th>
                      <th className="px-4 py-2">Seller</th>
                      <th className="px-4 py-2 text-right">Advance</th>
                      <th className="px-4 py-2 text-right">Delivered / Contracted</th>
                      <th className="px-4 py-2">Maturity</th>
                      <th className="px-4 py-2">Status</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#f1f3f5]">
                    {data.salamContracts.map((sc) => (
                      <tr key={sc.contractId} className="hover:bg-[#f8f9fa]">
                        <td className="px-4 py-2 font-mono font-bold text-[#0f4c3a]">{sc.contractNumber}</td>
                        <td className="px-4 py-2 text-[#212529]">{sc.itemName}</td>
                        <td className="px-4 py-2 font-mono text-[#495057]">{sc.sellerPartyId}</td>
                        <td className="px-4 py-2 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                          {fmtAsset(sc.totalAdvanceMinor, "USD")}
                        </td>
                        <td className="px-4 py-2 text-right font-mono text-[#495057] mizan-tabular">
                          {fmtAsset(sc.deliveredQtyMinor, "SPEC_UNIT")} / {fmtAsset(sc.contractedQtyMinor, "SPEC_UNIT")}
                        </td>
                        <td className="px-4 py-2 font-mono text-[#5b646c]">{sc.maturityDate}</td>
                        <td className="px-4 py-2"><StatusBadge status={sc.status} /></td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      )}

      {/* DEDICATED SALAM SHARIA & FATWA REFERENCE TAB */}
      {activeTab === "salam_sharia" && (
        <div className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[#0f4c3a]/25 bg-[#e6f4f1] px-5 py-3.5">
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <Sprout className="h-4 w-4 text-[#0f4c3a]" />
                <h2 className="text-sm font-bold text-[#0f172a]">
                  Salam · PSAK 403 (eks 103) · AAOIFI FAS 7 · KCP-BATU-DIPO
                </h2>
              </div>
              <p className="mt-1 font-mono text-[11px] text-[#334155]">
                DSN-MUI 05/2000 · 100% Upfront Ra&apos;sul Mal · Zero Multi-Asset Bridge Stranding
              </p>
            </div>
            <span className="rounded-md border border-[#0f4c3a]/30 bg-white px-3 py-1 font-mono text-[11px] font-bold text-[#0f4c3a]">
              ADVANCE 4-EYES: ALWAYS REQUIRED
            </span>
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            {[
              { title: "100% Upfront Ra'sul Mal", rule: "Capital must be paid in full at contract signing — deferring the Salam price converts it into bay' al-kali bi al-kali (prohibited)." },
              { title: "Verified Muslam Fih Specs", rule: "Commodity grade, unit, quantity, delivery warehouse, and maturity date must be unambiguously specified upfront." },
              { title: "Zero Late Penalty", rule: "Seller delays cannot trigger Riba penalties; only Shariah-compliant maturity extension or cancellation/refund is permitted." },
              { title: "Parallel Salam Separation", rule: "If the bank enters a Salam Paralel sale, it must be a legally independent contract not contingent on the first farmer delivery." },
            ].map((item) => (
              <div key={item.title} className="rounded-lg border border-[#dee2e6] bg-white p-4">
                <div className="text-xs font-bold text-[#0f4c3a]">{item.title}</div>
                <p className="mt-1.5 text-[11.5px] leading-relaxed text-[#495057]">{item.rule}</p>
              </div>
            ))}
          </div>

          <div className="rounded-lg border border-[#dee2e6] bg-white p-5">
            <h3 className="text-sm font-bold text-[#0f172a]">Salam GL Account Map (SLM-AGRI-01)</h3>
            <div className="mt-3 overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                  <tr>
                    <th className="px-3 py-2">GL Code</th>
                    <th className="px-3 py-2">Role</th>
                    <th className="px-3 py-2">Unit</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#f1f3f5]">
                  {[
                    { code: sb.salamAdvanceGlCode || "1220", role: "Salam Advance Receivable (Ra'sul Mal)", unit: "USD" },
                    { code: sb.salamInventoryGlCode || "1420", role: "Salam Delivered Warehouse Inventory", unit: "USD" },
                    { code: sb.specControlGlCode || "1225", role: "Undelivered Commodity Spec Control", unit: "SPEC_UNIT" },
                    { code: sb.specMemoGlCode || "9210", role: "Off-Balance Contra Spec Memo", unit: "SPEC_UNIT" },
                    { code: sb.multiAssetBridgeGlCode || "1910", role: "Multi-Asset Clearing Bridge (Must = 0)", unit: "USD / SPEC_UNIT" },
                    { code: spb.tradingGainGlCode || "4120", role: "Realized Salam Spot Trading Gain", unit: "USD" },
                    { code: spb.operatingLossGlCode || "5230", role: "Realized Salam Spot Operating Loss", unit: "USD" },
                  ].map((row) => (
                    <tr key={row.code}>
                      <td className="px-3 py-2 font-mono font-bold text-[#0f4c3a]">{row.code}</td>
                      <td className="px-3 py-2 text-[#212529]">{row.role}</td>
                      <td className="px-3 py-2 font-mono text-[10.5px] text-[#5b646c]">{row.unit}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* TAB 1: MURABAHA ORIGINATION & SCHEDULE VIEWER */}
      {activeTab === "murabaha_origination" && (
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
          {/* Left: Origination Form */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
            <div className="flex items-center justify-between border-b border-slate-100 pb-3">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Execute Murabaha Contract
                </h2>
                <p className="text-xs text-slate-500">
                  Consumes verified Qabd inventory &amp; posts 4-leg deferred
                  margin entry
                </p>
              </div>
            </div>

            <form onSubmit={handleExecuteMurabaha} className="mt-4 space-y-3.5">
              <div>
                <label
                  htmlFor="input-mrb-party"
                  className="block text-xs font-semibold text-slate-700"
                >
                  Active Customer (KYC Verified)
                </label>
                {data.activeCustomers.length > 0 ? (
                  <select
                    id="input-mrb-party"
                    value={partyId}
                    onChange={(e) => setPartyId(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  >
                    {data.activeCustomers.map((c) => (
                      <option key={c.partyId} value={c.partyId}>
                        {c.partyId} — {c.legalName} ({c.solvencyStatus})
                      </option>
                    ))}
                  </select>
                ) : (
                  <input
                    id="input-mrb-party"
                    type="text"
                    value={partyId}
                    onChange={(e) => setPartyId(e.target.value)}
                    placeholder="CUST-001"
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900"
                  />
                )}
              </div>

              <div>
                <label
                  htmlFor="input-mrb-lot"
                  className="block text-xs font-semibold text-slate-700"
                >
                  Bank-Owned Inventory Lot (Qabd Required)
                </label>
                {data.inventoryLots.length > 0 ? (
                  <select
                    id="input-mrb-lot"
                    value={effectiveLotId}
                    onChange={(e) => setLotId(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  >
                    {data.inventoryLots.map((l) => {
                      const avail =
                        BigInt(l.ownedQtyMinor) - BigInt(l.reservedQtyMinor);
                      return (
                        <option key={l.lotId} value={l.lotId}>
                          {l.sku} · {l.batchId} ({fmtAsset(avail, "SPEC_UNIT")}{" "}
                          avail · Cost {fmtAsset(l.totalCostMinor, "USD")} ·{" "}
                          {l.status})
                        </option>
                      );
                    })}
                  </select>
                ) : (
                  <input
                    id="input-mrb-lot"
                    type="text"
                    value={lotId}
                    onChange={(e) => setLotId(e.target.value)}
                    placeholder="No owned lots — receive goods in Procurement first"
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900"
                  />
                )}
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label
                    htmlFor="input-mrb-qty"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Quantity (SPEC_UNIT)
                  </label>
                  <input
                    id="input-mrb-qty"
                    type="text"
                    value={qtyStr}
                    onChange={(e) => setQtyStr(e.target.value)}
                    placeholder="2.000"
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
                <div>
                  <label
                    htmlFor="input-mrb-margin"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Agreed Markup (USD)
                  </label>
                  <input
                    id="input-mrb-margin"
                    type="text"
                    value={marginStr}
                    onChange={(e) => setMarginStr(e.target.value)}
                    placeholder="150.00"
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label
                    htmlFor="input-mrb-installments"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Installments (1–360)
                  </label>
                  <input
                    id="input-mrb-installments"
                    type="number"
                    min={1}
                    max={360}
                    value={installmentCount}
                    onChange={(e) => setInstallmentCount(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
                <div>
                  <label
                    htmlFor="input-mrb-first-due"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    First Due Date
                  </label>
                  <input
                    id="input-mrb-first-due"
                    type="date"
                    value={firstDueDate}
                    onChange={(e) => setFirstDueDate(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>
              </div>

              <div>
                <label
                  htmlFor="input-mrb-note"
                  className="block text-xs font-semibold text-slate-700"
                >
                  Contract Memo
                </label>
                <input
                  id="input-mrb-note"
                  type="text"
                  value={note}
                  onChange={(e) => setNote(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                />
              </div>

              {/* Exact BigInt Pre-Flight Summary */}
              {originationPreview && (
                <div
                  className={`rounded-lg border p-3 font-mono text-xs ${
                    originationPreview.insufficientInventory
                      ? "border-rose-200 bg-rose-50 text-rose-900"
                      : "border-slate-200 bg-slate-50 text-slate-800"
                  }`}
                >
                  {originationPreview.insufficientInventory ? (
                    <div className="flex items-start gap-2">
                      <AlertTriangle className="mt-0.5 h-3.5 w-3.5 shrink-0 text-rose-700" />
                      <div>
                        <div className="font-bold">
                          Qabd Guard Warning: Requested qty exceeds available
                          owned inventory ({fmtAsset(originationPreview.availQty, "SPEC_UNIT")}).
                        </div>
                        <div className="mt-0.5 text-[11px]">
                          Server will reject with INSUFFICIENT_OWNED_INVENTORY
                          before any ledger write.
                        </div>
                      </div>
                    </div>
                  ) : (
                    <div className="space-y-1">
                      <div className="flex justify-between">
                        <span className="text-slate-500">
                          Cost Principal (C):
                        </span>
                        <strong className="tabular-nums">
                          {fmtAsset(originationPreview.costMinor, "USD")}
                        </strong>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-slate-500">
                          Deferred Markup (M):
                        </span>
                        <strong className="tabular-nums">
                          {fmtAsset(originationPreview.marginMinor, "USD")}
                        </strong>
                      </div>
                      <div className="flex justify-between border-t border-slate-200 pt-1">
                        <span className="font-semibold text-slate-700">
                          Total Sale Price (S = C + M):
                        </span>
                        <strong className="text-emerald-800 tabular-nums">
                          {fmtAsset(originationPreview.saleMinor, "USD")}
                        </strong>
                      </div>
                      {(originationPreview.finalPrincipalRem > 0n ||
                        originationPreview.finalMarginRem > 0n) && (
                        <div className="pt-0.5 text-[11px] text-slate-600">
                          Final installment absorbs exact remainder: +
                          {originationPreview.finalPrincipalRem.toString()}¢
                          principal, +
                          {originationPreview.finalMarginRem.toString()}¢ margin.
                        </div>
                      )}
                      {originationPreview.requiresChecker && (
                        <div className="pt-0.5 text-[11px] font-bold text-amber-800">
                          &gt;= $25,000.00 — Will stage for Checker 4-eyes
                          approval.
                        </div>
                      )}
                    </div>
                  )}
                </div>
              )}

              <button
                id="btn-execute-murabaha"
                type="submit"
                disabled={isPending}
                className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:opacity-50"
              >
                <Scale className="h-3.5 w-3.5" />
                <span>
                  {isPending
                    ? "Executing Origination..."
                    : "Execute Murabaha Contract"}
                </span>
              </button>
            </form>
          </div>

          {/* Right: Contract Schedule Viewer */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 pb-3">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Deterministic BigInt Amortization Schedule
                </h2>
                <p className="text-xs text-slate-500">
                  Euclidean integer division with exact final-installment
                  remainder conservation
                </p>
              </div>
              {data.contracts.length > 0 && (
                <select
                  aria-label="Select Murabaha contract schedule"
                  id="select-schedule-contract"
                  value={effectiveContractId}
                  onChange={(e) => setSelectedContractId(e.target.value)}
                  className="rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs text-slate-900"
                >
                  {data.contracts.map((c) => (
                    <option key={c.contractId} value={c.contractId}>
                      {c.contractNumber} · {c.partyId} ({c.skuId})
                    </option>
                  ))}
                </select>
              )}
            </div>

            {selectedContract ? (
              <div className="mt-4 space-y-4">
                {/* Contract Header Strip */}
                <div
                  data-testid="selected-contract-summary"
                  className="grid grid-cols-2 gap-2.5 rounded-lg border border-slate-200 bg-slate-50/70 p-3 font-mono text-xs sm:grid-cols-4"
                >
                  <div>
                    <div className="text-[10px] text-slate-500 uppercase">
                      Contract
                    </div>
                    <div className="font-bold text-slate-900">
                      {selectedContract.contractNumber}
                    </div>
                    <div className="text-[11px] text-slate-600">
                      {selectedContract.partyId} · {selectedContract.skuId}
                    </div>
                  </div>
                  <div>
                    <div className="text-[10px] text-slate-500 uppercase">
                      Cost Principal (C)
                    </div>
                    <div className="font-bold text-slate-900 tabular-nums">
                      {fmtAsset(selectedContract.costPriceMinor, "USD")}
                    </div>
                    <div className="text-[11px] text-slate-600">
                      Qty: {fmtAsset(selectedContract.qtyMinor, "SPEC_UNIT")}
                    </div>
                  </div>
                  <div>
                    <div className="text-[10px] text-slate-500 uppercase">
                      Markup (M) / Total (S)
                    </div>
                    <div className="font-bold text-emerald-800 tabular-nums">
                      {fmtAsset(selectedContract.marginMinor, "USD")} /{" "}
                      {fmtAsset(selectedContract.totalSalePriceMinor, "USD")}
                    </div>
                    <div className="text-[11px] text-slate-600">
                      JE: {selectedContract.originationJournalEntryId}
                    </div>
                  </div>
                  <div className="flex flex-col items-start justify-between sm:items-end">
                    <span
                      className={`inline-block rounded border px-2 py-0.5 text-[10px] font-bold ${contractStatusStyle(
                        selectedContract.status
                      )}`}
                    >
                      {selectedContract.status}
                    </span>
                    <div className="text-[11px] text-slate-600">
                      Mat: {selectedContract.maturityDate}
                    </div>
                  </div>
                </div>

                {/* Installment Table */}
                <div className="overflow-x-auto rounded-lg border border-slate-200">
                  <table className="w-full text-left text-xs">
                    <thead className="border-b border-slate-200 bg-slate-50 font-mono text-[11px] text-slate-500 uppercase">
                      <tr>
                        <th className="px-3 py-2.5">#</th>
                        <th className="px-3 py-2.5">Due Date</th>
                        <th className="px-3 py-2.5 text-right">Principal</th>
                        <th className="px-3 py-2.5 text-right">Margin</th>
                        <th className="px-3 py-2.5 text-right">Total Due</th>
                        <th className="px-3 py-2.5 text-right">Remaining</th>
                        <th className="px-3 py-2.5">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-slate-100 font-mono">
                      {selectedInstallments.map((inst) => {
                        const remP =
                          BigInt(inst.principalDueMinor) -
                          BigInt(inst.paidPrincipalMinor) -
                          BigInt(inst.writtenOffPrincipalMinor);
                        const remM =
                          BigInt(inst.marginDueMinor) -
                          BigInt(inst.paidMarginMinor) -
                          BigInt(inst.waivedIbraMarginMinor) -
                          BigInt(inst.writtenOffMarginMinor);
                        const remTotal =
                          (remP > 0n ? remP : 0n) + (remM > 0n ? remM : 0n);
                        return (
                          <tr
                            key={inst.installmentId}
                            data-testid={`inst-row-${inst.seq}`}
                            className="hover:bg-slate-50/70"
                          >
                            <td className="px-3 py-2.5 font-bold text-slate-900">
                              {inst.seq}
                            </td>
                            <td className="px-3 py-2.5 text-slate-700">
                              {inst.dueDate}
                            </td>
                            <td
                              data-testid={`inst-principal-${inst.seq}`}
                              className="px-3 py-2.5 text-right text-slate-900 tabular-nums"
                            >
                              {fmtAsset(inst.principalDueMinor, "USD")}
                            </td>
                            <td
                              data-testid={`inst-margin-${inst.seq}`}
                              className="px-3 py-2.5 text-right text-emerald-800 tabular-nums"
                            >
                              {fmtAsset(inst.marginDueMinor, "USD")}
                            </td>
                            <td
                              data-testid={`inst-total-${inst.seq}`}
                              className="px-3 py-2.5 text-right font-bold text-slate-900 tabular-nums"
                            >
                              {fmtAsset(inst.totalDueMinor, "USD")}
                            </td>
                            <td
                              data-testid={`inst-remaining-${inst.seq}`}
                              className="px-3 py-2.5 text-right text-slate-700 tabular-nums"
                            >
                              {fmtAsset(remTotal, "USD")}
                            </td>
                            <td className="px-3 py-2.5">
                              <span
                                data-testid={`inst-status-${inst.seq}`}
                                className={`inline-block rounded border px-1.5 py-0.5 text-[10px] font-bold ${installmentStatusStyle(
                                  inst.status
                                )}`}
                              >
                                {inst.status}
                              </span>
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                    <tfoot className="border-t border-slate-200 bg-emerald-50/60 font-mono text-xs font-bold text-slate-900">
                      <tr data-testid="schedule-conservation-row">
                        <td className="px-3 py-2.5" colSpan={2}>
                          EXACT BIGINT SUM (ZERO DRIFT)
                        </td>
                        <td className="px-3 py-2.5 text-right tabular-nums">
                          {fmtAsset(selectedScheduleSums.sumP, "USD")}
                        </td>
                        <td className="px-3 py-2.5 text-right text-emerald-800 tabular-nums">
                          {fmtAsset(selectedScheduleSums.sumM, "USD")}
                        </td>
                        <td className="px-3 py-2.5 text-right tabular-nums">
                          {fmtAsset(selectedScheduleSums.sumT, "USD")}
                        </td>
                        <td className="px-3 py-2.5 text-right text-slate-700 tabular-nums">
                          {fmtAsset(
                            BigInt(selectedContract.outstandingPrincipalMinor) +
                              BigInt(
                                selectedContract.outstandingDeferredMarginMinor
                              ),
                            "USD"
                          )}
                        </td>
                        <td className="px-3 py-2.5 text-[10px] text-emerald-800">
                          CONSERVED
                        </td>
                      </tr>
                    </tfoot>
                  </table>
                </div>
              </div>
            ) : (
              <div className="mt-6 rounded-lg border border-dashed border-slate-200 p-8 text-center text-xs text-slate-500">
                No Murabaha contracts originated yet in {data.officeId}. Execute
                a contract from verified bank-owned inventory to generate a
                deterministic BigInt installment schedule.
              </div>
            )}
          </div>
        </div>
      )}

      {/* TAB 2: CONTRACTS REGISTER & TRANSACTIONS LEDGER */}
      {activeTab === "murabaha_portfolio" && (
        <div className="space-y-6">
          <div className="rounded-lg border border-[#dee2e6] bg-white">
            <div className="border-b border-slate-100 px-5 py-3.5">
              <h2 className="text-sm font-bold text-slate-900">
                Murabaha Financing Contracts ({data.contracts.length})
              </h2>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-slate-200 bg-slate-50 font-mono text-[11px] text-slate-500 uppercase">
                  <tr>
                    <th className="px-4 py-2.5">Contract</th>
                    <th className="px-4 py-2.5">Customer &amp; Asset</th>
                    <th className="px-4 py-2.5 text-right">Cost (C)</th>
                    <th className="px-4 py-2.5 text-right">Markup (M)</th>
                    <th className="px-4 py-2.5 text-right">Out. Principal</th>
                    <th className="px-4 py-2.5 text-right">Unaccrued (2310)</th>
                    <th className="px-4 py-2.5">Status / PAR</th>
                    <th className="px-4 py-2.5 text-right">Schedule</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 font-mono">
                  {data.contracts.length === 0 ? (
                    <tr>
                      <td
                        colSpan={8}
                        className="px-4 py-8 text-center font-sans text-slate-500"
                      >
                        No Murabaha contracts recorded yet.
                      </td>
                    </tr>
                  ) : (
                    data.contracts.map((c) => {
                      const isRowSelected = c.contractId === selectedContractId;
                      return (
                      <tr
                        key={c.contractId}
                        data-testid={`contract-row-${c.contractId}`}
                        onClick={() => setSelectedContractId(c.contractId)}
                        className={`cursor-pointer transition-colors ${
                          isRowSelected
                            ? "bg-[#e6f0ec]/55 hover:bg-[#e6f0ec]/75"
                            : "hover:bg-[#f8f9fa]"
                        }`}
                      >
                        <td className={`px-4 py-3 ${isRowSelected ? "border-l-4 border-l-[#0f4c3a]" : "border-l-4 border-l-transparent"}`}>
                          <div className="font-bold text-slate-900">
                            {c.contractNumber}
                          </div>
                          <div className="text-[11px] text-slate-500">
                            {c.originationBusinessDate} → {c.maturityDate}
                          </div>
                        </td>
                        <td className="px-4 py-3">
                          <div className="font-semibold text-slate-900">
                            {c.partyId}
                          </div>
                          <div className="text-[11px] text-slate-500">
                            {c.skuId} · {fmtAsset(c.qtyMinor, "SPEC_UNIT")}
                          </div>
                        </td>
                        <td className="px-4 py-3 text-right mizan-tabular">
                          {fmtAsset(c.costPriceMinor, "USD")}
                        </td>
                        <td className="px-4 py-3 text-right text-[#0f4c3a] mizan-tabular">
                          {fmtAsset(c.marginMinor, "USD")}
                        </td>
                        <td className="px-4 py-3 text-right font-bold mizan-tabular">
                          {fmtAsset(c.outstandingPrincipalMinor, "USD")}
                        </td>
                        <td className="px-4 py-3 text-right mizan-tabular">
                          {fmtAsset(c.unaccruedMarginMinor, "USD")}
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge status={c.status} />
                          <div className="mt-0.5 text-[10px] text-slate-500">
                            {c.parBucket} ({c.daysPastDue} DPD)
                          </div>
                        </td>
                        <td className="px-4 py-3 text-right">
                          <div className="inline-flex flex-wrap items-center justify-end gap-1">
                            <button
                              type="button"
                              onClick={(e) => {
                                e.stopPropagation();
                                setSelectedContractId(c.contractId);
                                setActiveTab("murabaha_origination");
                              }}
                              className="rounded border border-[#dee2e6] bg-white px-2 py-1 font-sans text-[10.5px] font-semibold text-[#334155] hover:bg-[#f1f5f9]"
                            >
                              Schedule
                            </button>
                            <button
                              type="button"
                              onClick={(e) => {
                                e.stopPropagation();
                                setSelectedContractId(c.contractId);
                                setActiveTab("murabaha_repayment");
                              }}
                              className="rounded border border-[#0f4c3a]/30 bg-[#e6f4f1] px-2 py-1 font-sans text-[10.5px] font-semibold text-[#0f4c3a] hover:bg-[#d1fae5]"
                            >
                              Repay
                            </button>
                            <button
                              type="button"
                              onClick={(e) => {
                                e.stopPropagation();
                                setSelectedContractId(c.contractId);
                                setActiveTab("murabaha_ibra_reversal");
                              }}
                              className="rounded border border-[#dee2e6] bg-white px-2 py-1 font-sans text-[10.5px] font-semibold text-[#334155] hover:bg-[#f1f5f9]"
                            >
                              Ibra&apos;
                            </button>
                          </div>
                        </td>
                      </tr>
                    );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </div>

          {/* Contract Transactions Log */}
          <div className="rounded-lg border border-[#dee2e6] bg-white">
            <div className="border-b border-slate-100 px-5 py-3.5">
              <h2 className="text-sm font-bold text-slate-900">
                Murabaha Contract Event Log
                {selectedContract ? ` — ${selectedContract.contractNumber}` : ""}{" "}
                ({selectedTransactions.length})
              </h2>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-slate-200 bg-slate-50 font-mono text-[11px] text-slate-500 uppercase">
                  <tr>
                    <th className="px-4 py-2.5">Seq / Tx ID</th>
                    <th className="px-4 py-2.5">Type</th>
                    <th className="px-4 py-2.5 text-right">Total</th>
                    <th className="px-4 py-2.5 text-right">Principal</th>
                    <th className="px-4 py-2.5 text-right">Margin</th>
                    <th className="px-4 py-2.5">Journal Entry</th>
                    <th className="px-4 py-2.5">Date</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 font-mono">
                  {selectedTransactions.length === 0 ? (
                    <tr>
                      <td
                        colSpan={7}
                        className="px-4 py-6 text-center font-sans text-slate-500"
                      >
                        Select a contract to inspect its chronological event
                        log.
                      </td>
                    </tr>
                  ) : (
                    selectedTransactions.map((tx) => (
                      <tr key={tx.txId} className="hover:bg-slate-50/70">
                        <td className="px-4 py-2.5 font-bold text-slate-900">
                          #{tx.seqNo} · {tx.txId}
                        </td>
                        <td className="px-4 py-2.5 text-slate-700">
                          {tx.txType}
                        </td>
                        <td className="px-4 py-2.5 text-right font-bold tabular-nums">
                          {fmtAsset(tx.totalAmountMinor, "USD")}
                        </td>
                        <td className="px-4 py-2.5 text-right tabular-nums">
                          {fmtAsset(tx.principalPortionMinor, "USD")}
                        </td>
                        <td className="px-4 py-2.5 text-right text-emerald-800 tabular-nums">
                          {fmtAsset(tx.marginPortionMinor, "USD")}
                        </td>
                        <td className="px-4 py-2.5 text-slate-600">
                          {tx.journalEntryId}
                        </td>
                        <td className="px-4 py-2.5 text-slate-600">
                          {tx.businessDate}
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

      {/* TAB 3: REPAYMENT WATERFALL & OVERPAYMENT SUSPENSE (STEP 08B) */}
      {activeTab === "murabaha_repayment" && (
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
          {/* Left: Repayment Form */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
            <div className="flex items-start justify-between gap-2 border-b border-slate-100 pb-3">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Post Murabaha Repayment
                </h2>
                <p className="text-xs text-slate-500">
                  Waterfall: Ta&apos;widh → Overdue P/M → Current P/M → Suspense
                  (2140)
                </p>
              </div>
            </div>

            {data.contracts.length === 0 ? (
              <div className="mt-4 rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-500">
                Originate a Murabaha contract first to collect repayments.
              </div>
            ) : (
              <form onSubmit={handleRepayMurabaha} className="mt-4 space-y-3.5">
                <div>
                  <label
                    htmlFor="select-repay-contract"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Target Murabaha Contract
                  </label>
                  <select
                    id="select-repay-contract"
                    value={effectiveContractId}
                    onChange={(e) => setSelectedContractId(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  >
                    {data.contracts.map((c) => (
                      <option key={c.contractId} value={c.contractId}>
                        {c.contractNumber} · {c.partyId} · {c.status} (Rem{" "}
                        {fmtAsset(
                          BigInt(c.outstandingPrincipalMinor) +
                            BigInt(c.outstandingDeferredMarginMinor) +
                            BigInt(c.outstandingTawidhMinor),
                          "USD"
                        )}
                        )
                      </option>
                    ))}
                  </select>
                </div>

                {selectedContract && (
                  <div className="grid grid-cols-3 gap-2 rounded-lg border border-slate-200 bg-slate-50 p-2.5 font-mono text-[11px]">
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">
                        Rem Principal
                      </div>
                      <div className="font-bold text-slate-900 tabular-nums">
                        {fmtAsset(
                          selectedContract.outstandingPrincipalMinor,
                          "USD"
                        )}
                      </div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">
                        Rem Margin
                      </div>
                      <div className="font-bold text-emerald-800 tabular-nums">
                        {fmtAsset(
                          selectedContract.outstandingDeferredMarginMinor,
                          "USD"
                        )}
                      </div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">
                        Suspense (2140)
                      </div>
                      <div
                        data-testid="repay-contract-suspense"
                        className="font-bold text-amber-800 tabular-nums"
                      >
                        {fmtAsset(
                          selectedContract.overpaymentSuspenseMinor,
                          "USD"
                        )}
                      </div>
                    </div>
                  </div>
                )}

                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label
                      htmlFor="input-repay-amount"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Payment Amount (USD)
                    </label>
                    <input
                      id="input-repay-amount"
                      type="text"
                      value={repayAmountStr}
                      onChange={(e) => setRepayAmountStr(e.target.value)}
                      placeholder="200.00"
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    />
                  </div>
                  <div>
                    <label
                      htmlFor="select-repay-channel"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Funding Channel
                    </label>
                    <select
                      id="select-repay-channel"
                      value={repayPaymentType}
                      onChange={(e) =>
                        setRepayPaymentType(
                          e.target.value as PaymentChannelOption
                        )
                      }
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    >
                      <option value="VAULT">VAULT (1110 Cash Vault)</option>
                      <option value="WIRE">WIRE (1140 Nostro Bank)</option>
                      <option value="TELLER">
                        TELLER (1120 Teller Drawer)
                      </option>
                      <option value="DEPOSIT_AUTO">
                        DEPOSIT_AUTO (2110 Customer Wadiah)
                      </option>
                    </select>
                  </div>
                </div>

                {repayPaymentType === "DEPOSIT_AUTO" && (
                  <div>
                    <label
                      htmlFor="select-repay-deposit-account"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Source USD Deposit Account
                    </label>
                    {selectedCustomerDeposits.length > 0 ? (
                      <select
                        id="select-repay-deposit-account"
                        value={effectiveRepayAccountId}
                        onChange={(e) => setRepayAccountId(e.target.value)}
                        className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                      >
                        {selectedCustomerDeposits.map((a) => (
                          <option key={a.accountId} value={a.accountId}>
                            {a.accountNumber} · {a.partyId} (Avail{" "}
                            {fmtAsset(a.availableBalanceMinor, "USD")})
                          </option>
                        ))}
                      </select>
                    ) : (
                      <p
                        role="alert"
                        className="mt-1 rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-900"
                      >
                        No eligible USD deposit accounts found for customer{" "}
                        <span className="font-mono font-semibold">
                          {selectedContract?.partyId ?? "selected contract"}
                        </span>
                        . Open a USD Wadiah account for this customer or choose another payment channel.
                      </p>
                    )}
                  </div>
                )}

                {repayPaymentType === "TELLER" && (
                  <div>
                    <label
                      htmlFor="select-repay-teller-session"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Open Teller Shift Session
                    </label>
                    {data.openTellerSessions.length > 0 ? (
                      <select
                        id="select-repay-teller-session"
                        value={effectiveRepayTellerId}
                        onChange={(e) =>
                          setRepayTellerSessionId(e.target.value)
                        }
                        className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                      >
                        {data.openTellerSessions.map((s) => (
                          <option key={s.sessionId} value={s.sessionId}>
                            {s.sessionId} · {s.tellerUserId} (Drawer{" "}
                            {fmtAsset(s.expectedCashMinor, "USD")})
                          </option>
                        ))}
                      </select>
                    ) : (
                      <input
                        id="select-repay-teller-session"
                        type="text"
                        value={repayTellerSessionId}
                        onChange={(e) =>
                          setRepayTellerSessionId(e.target.value)
                        }
                        placeholder="No open teller session in office"
                        className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900"
                      />
                    )}
                  </div>
                )}

                <div>
                  <label
                    htmlFor="input-repay-note"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Repayment Memo
                  </label>
                  <input
                    id="input-repay-note"
                    type="text"
                    value={repayNote}
                    onChange={(e) => setRepayNote(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>

                {repaymentPreview && (
                  <div
                    className={`rounded-lg border p-3 font-mono text-xs ${
                      repaymentPreview.overpayment > 0n
                        ? "border-amber-200 bg-amber-50/70 text-amber-950"
                        : "border-slate-200 bg-slate-50 text-slate-800"
                    }`}
                  >
                    <div className="flex justify-between">
                      <span className="text-slate-600">
                        Total Remaining Due:
                      </span>
                      <strong className="tabular-nums">
                        {fmtAsset(repaymentPreview.totalRem, "USD")}
                      </strong>
                    </div>
                    <div className="mt-1 flex justify-between">
                      <span className="text-slate-600">
                        Overpayment Suspense (2140):
                      </span>
                      <strong className="tabular-nums">
                        {fmtAsset(repaymentPreview.overpayment, "USD")}
                      </strong>
                    </div>
                    <div className="mt-1 border-t border-slate-200 pt-1 text-[11px]">
                      {repaymentPreview.overpayment > 0n
                        ? "Excess routes strictly to Liability GL 2140 (zero negative receivables) and closes contract as CLOSED_PAID."
                        : repaymentPreview.willClose
                          ? "Exact payoff — contract will close as CLOSED_PAID."
                          : "Partial / scheduled installment repayment — contract stays ACTIVE."}
                    </div>
                  </div>
                )}

                <button
                  id="btn-submit-repayment"
                  type="submit"
                  disabled={
                    isPending ||
                    !selectedContract ||
                    (repayPaymentType === "DEPOSIT_AUTO" &&
                      selectedCustomerDeposits.length === 0)
                  }
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:cursor-not-allowed disabled:opacity-50"
                >
                  <ArrowDownUp className="h-3.5 w-3.5" />
                  <span>
                    {isPending
                      ? "Allocating Waterfall..."
                      : "Post Repayment"}
                  </span>
                </button>
              </form>
            )}
          </div>

          {/* Right: Live Installment Waterfall Progress */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 pb-3">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Live Installment Allocation Status
                </h2>
                <p className="text-xs text-slate-500">
                  Real-time paid vs. remaining principal &amp; margin per
                  installment
                </p>
              </div>
              {selectedContract && (
                <span
                  data-testid="repay-contract-status"
                  className={`inline-block rounded border px-2 py-0.5 font-mono text-[11px] font-bold ${contractStatusStyle(
                    selectedContract.status
                  )}`}
                >
                  {selectedContract.contractNumber} · {selectedContract.status}
                </span>
              )}
            </div>

            {selectedContract ? (
              <div className="mt-4 overflow-x-auto rounded-lg border border-slate-200">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-slate-200 bg-slate-50 font-mono text-[11px] text-slate-500 uppercase">
                    <tr>
                      <th className="px-3 py-2.5">#</th>
                      <th className="px-3 py-2.5">Due Date</th>
                      <th className="px-3 py-2.5 text-right">Due (P / M)</th>
                      <th className="px-3 py-2.5 text-right">Paid (P / M)</th>
                      <th className="px-3 py-2.5 text-right">Remaining</th>
                      <th className="px-3 py-2.5">Status</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 font-mono">
                    {selectedInstallments.map((inst) => {
                      const remP =
                        BigInt(inst.principalDueMinor) -
                        BigInt(inst.paidPrincipalMinor) -
                        BigInt(inst.writtenOffPrincipalMinor);
                      const remM =
                        BigInt(inst.marginDueMinor) -
                        BigInt(inst.paidMarginMinor) -
                        BigInt(inst.waivedIbraMarginMinor) -
                        BigInt(inst.writtenOffMarginMinor);
                      const remTotal =
                        (remP > 0n ? remP : 0n) + (remM > 0n ? remM : 0n);
                      return (
                        <tr
                          key={inst.installmentId}
                          data-testid={`repay-inst-row-${inst.seq}`}
                          className="hover:bg-slate-50/70"
                        >
                          <td className="px-3 py-2.5 font-bold text-slate-900">
                            {inst.seq}
                          </td>
                          <td className="px-3 py-2.5 text-slate-700">
                            {inst.dueDate}
                          </td>
                          <td className="px-3 py-2.5 text-right tabular-nums">
                            <div>
                              {fmtAsset(inst.principalDueMinor, "USD")}
                            </div>
                            <div className="text-[10px] text-emerald-800">
                              + {fmtAsset(inst.marginDueMinor, "USD")}
                            </div>
                          </td>
                          <td className="px-3 py-2.5 text-right tabular-nums">
                            <div className="text-slate-900">
                              {fmtAsset(inst.paidPrincipalMinor, "USD")}
                            </div>
                            <div className="text-[10px] text-emerald-700">
                              + {fmtAsset(inst.paidMarginMinor, "USD")}
                            </div>
                          </td>
                          <td
                            data-testid={`repay-inst-rem-${inst.seq}`}
                            className="px-3 py-2.5 text-right font-bold text-slate-900 tabular-nums"
                          >
                            {fmtAsset(remTotal, "USD")}
                          </td>
                          <td className="px-3 py-2.5">
                            <span
                              data-testid={`repay-inst-status-${inst.seq}`}
                              className={`inline-block rounded border px-1.5 py-0.5 text-[10px] font-bold ${installmentStatusStyle(
                                inst.status
                              )}`}
                            >
                              {inst.status}
                            </span>
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            ) : (
              <div className="mt-4 rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-500">
                Select a contract to inspect its installment allocation status.
              </div>
            )}
          </div>
        </div>
      )}

      {/* TAB 4: EARLY SETTLEMENT (IBRA) & CHRONOLOGICAL LIFO REVERSAL (STEP 08B) */}
      {activeTab === "murabaha_ibra_reversal" && (
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
          {/* Left: Early Settlement (Ibra) Form */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
            <div className="flex items-start justify-between gap-2 border-b border-slate-100 pb-3">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Early Settlement &amp; Voluntary Ibra
                </h2>
                <p className="text-xs text-slate-500">
                  AAOIFI SS No. 8: DR 2310 / CR 1215 rebate + final recognition
                  to 4110
                </p>
              </div>
            </div>

            {data.contracts.length === 0 ? (
              <div className="mt-4 rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-500">
                Originate a Murabaha contract first to run Early Settlement.
              </div>
            ) : (
              <form
                onSubmit={handleEarlySettleIbra}
                className="mt-4 space-y-3.5"
              >
                <div>
                  <label
                    htmlFor="select-ibra-contract"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Target Murabaha Contract
                  </label>
                  <select
                    id="select-ibra-contract"
                    value={effectiveContractId}
                    onChange={(e) => setSelectedContractId(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  >
                    {data.contracts.map((c) => (
                      <option key={c.contractId} value={c.contractId}>
                        {c.contractNumber} · {c.partyId} · {c.status} (Unaccrued{" "}
                        {fmtAsset(c.unaccruedMarginMinor, "USD")})
                      </option>
                    ))}
                  </select>
                </div>

                {selectedContract && (
                  <div className="grid grid-cols-2 gap-2 rounded-lg border border-slate-200 bg-slate-50 p-2.5 font-mono text-[11px]">
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">
                        Unaccrued Margin Cap (2310)
                      </div>
                      <div className="font-bold text-emerald-800 tabular-nums">
                        {fmtAsset(selectedContract.unaccruedMarginMinor, "USD")}
                      </div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">
                        Status
                      </div>
                      <div
                        data-testid="ibra-contract-status"
                        className="font-bold text-slate-900"
                      >
                        {selectedContract.status}
                      </div>
                    </div>
                  </div>
                )}

                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label
                      htmlFor="input-ibra-rebate"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Voluntary Ibra Rebate (USD)
                    </label>
                    <input
                      id="input-ibra-rebate"
                      type="text"
                      value={ibraRebateStr}
                      onChange={(e) => setIbraRebateStr(e.target.value)}
                      placeholder="50.00"
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    />
                  </div>
                  <div>
                    <label
                      htmlFor="select-ibra-channel"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Settlement Channel
                    </label>
                    <select
                      id="select-ibra-channel"
                      value={ibraPaymentType}
                      onChange={(e) =>
                        setIbraPaymentType(
                          e.target.value as PaymentChannelOption
                        )
                      }
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                    >
                      <option value="VAULT">VAULT (1110 Cash Vault)</option>
                      <option value="WIRE">WIRE (1140 Nostro Bank)</option>
                      <option value="TELLER">
                        TELLER (1120 Teller Drawer)
                      </option>
                      <option value="DEPOSIT_AUTO">
                        DEPOSIT_AUTO (2110 Customer Wadiah)
                      </option>
                    </select>
                  </div>
                </div>

                {ibraPaymentType === "DEPOSIT_AUTO" && (
                  <div>
                    <label
                      htmlFor="select-ibra-deposit-account"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Source USD Deposit Account
                    </label>
                    {selectedCustomerDeposits.length > 0 ? (
                      <select
                        id="select-ibra-deposit-account"
                        value={effectiveIbraAccountId}
                        onChange={(e) => setIbraAccountId(e.target.value)}
                        className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                      >
                        {selectedCustomerDeposits.map((a) => (
                          <option key={a.accountId} value={a.accountId}>
                            {a.accountNumber} · {a.partyId} (Avail{" "}
                            {fmtAsset(a.availableBalanceMinor, "USD")})
                          </option>
                        ))}
                      </select>
                    ) : (
                      <p
                        role="alert"
                        className="mt-1 rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-900"
                      >
                        No eligible USD deposit accounts found for customer{" "}
                        <span className="font-mono font-semibold">
                          {selectedContract?.partyId ?? "selected contract"}
                        </span>
                        . Open a USD Wadiah account for this customer or choose another payment channel.
                      </p>
                    )}
                  </div>
                )}

                {ibraPaymentType === "TELLER" && (
                  <div>
                    <label
                      htmlFor="select-ibra-teller-session"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Open Teller Shift Session
                    </label>
                    {data.openTellerSessions.length > 0 ? (
                      <select
                        id="select-ibra-teller-session"
                        value={effectiveIbraTellerId}
                        onChange={(e) => setIbraTellerSessionId(e.target.value)}
                        className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                      >
                        {data.openTellerSessions.map((s) => (
                          <option key={s.sessionId} value={s.sessionId}>
                            {s.sessionId} · {s.tellerUserId} (Drawer{" "}
                            {fmtAsset(s.expectedCashMinor, "USD")})
                          </option>
                        ))}
                      </select>
                    ) : (
                      <input
                        id="select-ibra-teller-session"
                        type="text"
                        value={ibraTellerSessionId}
                        onChange={(e) => setIbraTellerSessionId(e.target.value)}
                        placeholder="No open teller session in office"
                        className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900"
                      />
                    )}
                  </div>
                )}

                <div>
                  <label
                    htmlFor="input-ibra-note"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Early Settlement Memo
                  </label>
                  <input
                    id="input-ibra-note"
                    type="text"
                    value={ibraNote}
                    onChange={(e) => setIbraNote(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                  />
                </div>

                {ibraPreview && (
                  <div
                    className={`rounded-lg border p-3 font-mono text-xs ${
                      ibraPreview.exceedsCap
                        ? "border-rose-200 bg-rose-50 text-rose-900"
                        : "border-slate-200 bg-slate-50 text-slate-800"
                    }`}
                  >
                    {ibraPreview.exceedsCap ? (
                      <div className="font-bold">
                        Exceeds unaccrued margin cap (
                        {fmtAsset(ibraPreview.cap, "USD")}). Server will reject
                        with IBRA_EXCEEDS_UNACCRUED_MARGIN.
                      </div>
                    ) : (
                      <div className="space-y-1">
                        <div className="flex justify-between">
                          <span className="text-slate-500">
                            Ibra Cancelled (DR 2310 / CR 1215):
                          </span>
                          <strong className="tabular-nums">
                            {fmtAsset(ibraPreview.rebate, "USD")}
                          </strong>
                        </div>
                        <div className="flex justify-between">
                          <span className="text-slate-500">
                            Final Margin Recognized (DR 2310 / CR 4110):
                          </span>
                          <strong className="text-emerald-800 tabular-nums">
                            {fmtAsset(ibraPreview.recognizedFinal, "USD")}
                          </strong>
                        </div>
                        <div className="flex justify-between border-t border-slate-200 pt-1">
                          <span className="font-semibold text-slate-700">
                            Net Cash Payoff:
                          </span>
                          <strong className="text-slate-900 tabular-nums">
                            {fmtAsset(ibraPreview.netPayoff, "USD")}
                          </strong>
                        </div>
                      </div>
                    )}
                  </div>
                )}

                <button
                  id="btn-submit-early-settle"
                  type="submit"
                  disabled={
                    isPending ||
                    !selectedContract ||
                    (ibraPaymentType === "DEPOSIT_AUTO" &&
                      selectedCustomerDeposits.length === 0)
                  }
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:cursor-not-allowed disabled:opacity-50"
                >
                  <Gift className="h-3.5 w-3.5" />
                  <span>
                    {isPending
                      ? "Executing Early Settlement..."
                      : "Execute Early Settlement"}
                  </span>
                </button>
              </form>
            )}
          </div>

          {/* Right: Chronological LIFO Transaction Reversal */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
            <div className="flex items-start justify-between gap-2 border-b border-slate-100 pb-3">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Chronological LIFO Transaction Reversal
                </h2>
                <p className="text-xs text-slate-500">
                  Posts Mirror JE, restores installments &amp; 2140 suspense,
                  reopens CLOSED_PAID → ACTIVE (&gt;=$5,000 Checker gated)
                </p>
              </div>
            </div>

            <div className="mt-4 space-y-3">
              <div>
                <label
                  htmlFor="input-reversal-reason"
                  className="block text-xs font-semibold text-slate-700"
                >
                  Audit Reversal Reason (Mandatory)
                </label>
                <input
                  id="input-reversal-reason"
                  type="text"
                  value={reversalReason}
                  onChange={(e) => setReversalReason(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:border-emerald-600 focus:outline-none"
                />
              </div>

              <div className="overflow-x-auto rounded-lg border border-[#dee2e6]">
                <table className="w-full table-fixed text-left text-xs">
                  <thead className="border-b border-[#dee2e6] bg-[#f8f9fa] font-mono text-[10.5px] text-[#5b646c] uppercase">
                    <tr>
                      <th className="w-[24%] px-2.5 py-2">Seq / Ref</th>
                      <th className="w-[26%] px-2 py-2">Type / Date</th>
                      <th className="w-[17%] px-2 py-2 text-right">Amount</th>
                      <th className="w-[15%] px-2 py-2">State</th>
                      <th className="w-[18%] px-2.5 py-2 text-right">Action</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#f1f3f5] font-mono">
                    {selectedTransactions.length === 0 ? (
                      <tr>
                        <td
                          colSpan={5}
                          className="px-4 py-6 text-center font-sans text-[#5b646c]"
                        >
                          No transactions recorded for this contract yet.
                        </td>
                      </tr>
                    ) : (
                      selectedTransactions.map((tx) => {
                        const isLifoTop = tx.txId === latestEligibleLifoTxId;
                        const isReversibleType =
                          tx.txType === "REPAYMENT" ||
                          tx.txType === "EARLY_SETTLEMENT_IBRA";
                        return (
                          <tr
                            key={tx.txId}
                            data-testid={`lifo-tx-row-${tx.txId}`}
                            className="hover:bg-[#f8f9fa]"
                          >
                            <td className="px-2.5 py-2">
                              <div className="truncate font-bold text-[#0f172a]" title={tx.txId}>
                                #{tx.seqNo} · {tx.txId}
                              </div>
                              <div className="truncate text-[10px] text-[#5b646c]" title={tx.journalEntryId}>
                                {tx.journalEntryId}
                              </div>
                            </td>
                            <td className="px-2 py-2">
                              <div className="truncate font-semibold text-[#212529]" title={tx.txType}>
                                {tx.txType}
                              </div>
                              <div className="truncate text-[10px] text-[#5b646c]">
                                {tx.businessDate}
                                {tx.paymentType ? ` · ${tx.paymentType}` : ""}
                              </div>
                            </td>
                            <td className="px-2 py-2 text-right font-bold whitespace-nowrap text-[#0f172a] mizan-tabular">
                              {fmtAsset(tx.totalAmountMinor, "USD")}
                            </td>
                            <td className="px-2 py-2 whitespace-nowrap">
                              {tx.reversed ? (
                                <StatusBadge status="REVERSED" />
                              ) : isLifoTop && isReversibleType ? (
                                <span className="inline-block rounded border border-[#0f4c3a]/30 bg-[#e6f4f1] px-1.5 py-0.5 text-[10px] font-bold text-[#0f4c3a]">
                                  LIFO TOP
                                </span>
                              ) : tx.txType === "REVERSAL" ? (
                                <StatusBadge status="REVERSED" label="MIRROR" />
                              ) : (
                                <StatusBadge status="POSTED" />
                              )}
                            </td>
                            <td className="px-2.5 py-2 text-right whitespace-nowrap">
                              {isReversibleType && !tx.reversed && (
                                <button
                                  id={`btn-lifo-reverse-${tx.txId}`}
                                  data-testid={`btn-lifo-reverse-seq-${tx.seqNo}`}
                                  type="button"
                                  disabled={isPending || !isLifoTop}
                                  title={
                                    isLifoTop
                                      ? "Reverse newest eligible transaction"
                                      : "Strict LIFO: reverse the newest transaction first"
                                  }
                                  onClick={() => handleReverseTx(tx.txId)}
                                  className={`inline-flex items-center gap-1 rounded-md border px-2 py-1 font-sans text-[11px] font-semibold whitespace-nowrap disabled:cursor-not-allowed disabled:opacity-45 ${
                                    isLifoTop
                                      ? "border-rose-300 bg-rose-600 text-white hover:bg-rose-700"
                                      : "border-[#dee2e6] bg-white text-[#5b646c]"
                                  }`}
                                >
                                  <RotateCcw className="h-3 w-3 shrink-0" />
                                  <span>Reverse</span>
                                </button>
                              )}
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
        </div>
      )}

      {/* TAB 5: PERIODIC MARGIN ACCRUALS & SOLVENCY-GATED TA'ZIR / TA'WIDH (STEP 08C) */}
      {activeTab === "murabaha_accruals_overdue" && (
        <div className="space-y-6">
          {/* Overdue & Charity GL Telemetry Strip */}
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
              <div className="flex items-center justify-between text-xs font-medium text-slate-500">
                <span>
                  Charity / Ta&apos;zir Pool ({cb.charityTazirGlCode || "2410"})
                </span>
                <HeartHandshake className="h-4 w-4 text-emerald-700" />
              </div>
              <div
                data-testid="mrb-gl-2410"
                className="mt-1.5 font-mono text-xl font-bold text-slate-900 tabular-nums"
              >
                {fmtAsset(cb.charityTazirMinor, "USD")}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-emerald-800">
                Strict LIABILITY segregation · Zero 4xxx Income
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
              <div className="flex items-center justify-between text-xs font-medium text-slate-500">
                <span>
                  Ta&apos;widh Receivable ({lb.tawidhReceivableGlCode || "1240"})
                </span>
                <FileWarning className="h-4 w-4 text-amber-700" />
              </div>
              <div
                data-testid="mrb-gl-1240"
                className="mt-1.5 font-mono text-xl font-bold text-slate-900 tabular-nums"
              >
                {fmtAsset(lb.tawidhReceivableMinor, "USD")}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                Verified direct-cost receivable
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
              <div className="flex items-center justify-between text-xs font-medium text-slate-500">
                <span>
                  Ta&apos;widh Recovery Income (
                  {lb.tawidhRecoveryIncomeGlCode || "4230"})
                </span>
                <ShieldCheck className="h-4 w-4 text-sky-700" />
              </div>
              <div
                data-testid="mrb-gl-4230"
                className="mt-1.5 font-mono text-xl font-bold text-slate-900 tabular-nums"
              >
                {fmtAsset(lb.tawidhRecoveryIncomeMinor, "USD")}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                Evidence-capped actual cost recovery
              </div>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
            {/* Left: Periodic Margin Accrual Panel */}
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
              <div className="flex items-center justify-between border-b border-slate-100 pb-3">
                <div>
                  <h2 className="text-sm font-bold text-slate-900">
                    Periodic Margin Accrual
                  </h2>
                  <p className="text-xs text-slate-500">
                    Recognizes earned deferred margin (DR{" "}
                    {cb.unearnedMarginGlCode || "2310"} / CR{" "}
                    {cb.recognizedMarginGlCode || "4110"})
                  </p>
                </div>
              </div>

              <form onSubmit={handleAccrueMargin} className="mt-4 space-y-3.5">
                <div>
                  <label
                    htmlFor="select-accrual-contract"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Target Murabaha Contract
                  </label>
                  <select
                    id="select-accrual-contract"
                    value={effectiveContractId}
                    onChange={(e) => setSelectedContractId(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                  >
                    {data.contracts.map((c) => (
                      <option key={c.contractId} value={c.contractId}>
                        {c.contractNumber} · {c.partyId} · {c.status} (Unaccrued{" "}
                        {fmtAsset(c.unaccruedMarginMinor, "USD")})
                      </option>
                    ))}
                  </select>
                </div>

                {selectedContract && (
                  <div className="grid grid-cols-2 gap-2.5 rounded-lg border border-slate-200 bg-slate-50 p-3 font-mono text-xs">
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">
                        Accrued Margin
                      </div>
                      <div
                        data-testid="selected-contract-accrued-margin"
                        className="font-bold text-emerald-800 tabular-nums"
                      >
                        {fmtAsset(selectedContract.accruedMarginMinor, "USD")}
                      </div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">
                        Unaccrued Margin
                      </div>
                      <div
                        data-testid="selected-contract-unaccrued-margin"
                        className="font-bold text-slate-900 tabular-nums"
                      >
                        {fmtAsset(selectedContract.unaccruedMarginMinor, "USD")}
                      </div>
                    </div>
                  </div>
                )}

                <label className="flex items-start gap-2 rounded-lg border border-slate-200 bg-slate-50/60 p-3 text-xs text-slate-700">
                  <input
                    id="input-accrue-next-unaccrued"
                    type="checkbox"
                    checked={accrueNextUnaccrued}
                    onChange={(e) => setAccrueNextUnaccrued(e.target.checked)}
                    className="mt-0.5 h-3.5 w-3.5 rounded border-slate-300 text-emerald-700"
                  />
                  <span>
                    <strong className="text-slate-900">
                      Accrue next unaccrued installment
                    </strong>{" "}
                    (demo trigger when{" "}
                    <span className="font-mono">dueDate &gt; businessDate</span>
                    ; EOD COB runs strictly with{" "}
                    <span className="font-mono">dueDate &lt;= businessDate</span>
                    )
                  </span>
                </label>

                <button
                  id="btn-accrue-margin"
                  type="submit"
                  disabled={isPending || !selectedContract}
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:opacity-50"
                >
                  <Clock className="h-3.5 w-3.5" />
                  <span>
                    {isPending
                      ? "Posting Margin Accrual..."
                      : "Accrue Margin"}
                  </span>
                </button>
              </form>

              {selectedInstallments.length > 0 && (
                <div className="mt-4 overflow-x-auto rounded-lg border border-slate-200">
                  <table className="min-w-full divide-y divide-slate-200 text-left font-mono text-[11px]">
                    <thead className="bg-slate-50 text-slate-500 uppercase">
                      <tr>
                        <th className="px-2.5 py-2">#</th>
                        <th className="px-2.5 py-2">Due Date</th>
                        <th className="px-2.5 py-2 text-right">Margin Due</th>
                        <th className="px-2.5 py-2 text-right">Accrued</th>
                        <th className="px-2.5 py-2">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-slate-100 bg-white">
                      {selectedInstallments.map((inst) => (
                        <tr key={inst.installmentId}>
                          <td className="px-2.5 py-1.5 font-bold">#{inst.seq}</td>
                          <td className="px-2.5 py-1.5 whitespace-nowrap">
                            {inst.dueDate}
                          </td>
                          <td className="px-2.5 py-1.5 text-right tabular-nums">
                            {fmtAsset(inst.marginDueMinor, "USD")}
                          </td>
                          <td className="px-2.5 py-1.5 text-right font-semibold text-emerald-800 tabular-nums">
                            {fmtAsset(inst.accruedMarginMinor, "USD")}
                          </td>
                          <td className="px-2.5 py-1.5 whitespace-nowrap">
                            <span
                              className={`inline-block rounded border px-1.5 py-0.5 text-[10px] font-bold ${installmentStatusStyle(inst.status)}`}
                            >
                              {inst.status}
                            </span>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>

            {/* Right: Solvency-Gated Overdue Charges (Ta'zir & Ta'widh) */}
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
              <div className="flex items-center justify-between border-b border-slate-100 pb-3">
                <div>
                  <h2 className="text-sm font-bold text-slate-900">
                    Solvency-Gated Overdue Charges (Ta&apos;zir &amp; Ta&apos;widh)
                  </h2>
                  <p className="text-xs text-slate-500">
                    AAOIFI Shariah Standard 8: Ta&apos;zir requires verified
                    solvency &amp; posts strictly to Charity Liability (
                    {cb.charityTazirGlCode || "2410"})
                  </p>
                </div>
              </div>

              <form onSubmit={handleApplyOverdue} className="mt-4 space-y-3.5">
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                  <div>
                    <label
                      htmlFor="input-overdue-mode"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Overdue Policy Mode
                    </label>
                    <select
                      id="input-overdue-mode"
                      value={overduePolicyMode}
                      onChange={(e) =>
                        setOverduePolicyMode(
                          e.target.value as OverduePolicyOption
                        )
                      }
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                    >
                      <option value="TAZIR_CHARITY">
                        TAZIR_CHARITY (Charity 2410)
                      </option>
                      <option value="TAWIDH_RECOVERY">
                        TAWIDH_RECOVERY (Actual Cost)
                      </option>
                    </select>
                  </div>

                  <div>
                    <label
                      htmlFor="input-overdue-amount"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Amount (USD)
                    </label>
                    <input
                      id="input-overdue-amount"
                      type="text"
                      value={overdueAmountStr}
                      onChange={(e) => setOverdueAmountStr(e.target.value)}
                      placeholder="25.00"
                      className="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2 font-mono text-xs text-slate-900"
                    />
                  </div>

                  <div>
                    <label
                      htmlFor="input-overdue-channel"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Funding Channel
                    </label>
                    <select
                      id="input-overdue-channel"
                      value={overduePaymentType}
                      onChange={(e) =>
                        setOverduePaymentType(
                          e.target.value as PaymentChannelOption
                        )
                      }
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                    >
                      <option value="VAULT">VAULT (1110)</option>
                      <option value="WIRE">WIRE (1140)</option>
                      <option value="TELLER">TELLER (1120)</option>
                      <option value="DEPOSIT_AUTO">DEPOSIT_AUTO (2110)</option>
                    </select>
                  </div>
                </div>

                {overduePaymentType === "DEPOSIT_AUTO" && (
                  <div>
                    <label
                      htmlFor="input-overdue-account"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Customer Deposit Account
                    </label>
                    {selectedCustomerDeposits.length > 0 ? (
                      <select
                        id="input-overdue-account"
                        value={effectiveOverdueAccountId}
                        onChange={(e) => setOverdueAccountId(e.target.value)}
                        className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                      >
                        {selectedCustomerDeposits.map((a) => (
                          <option key={a.accountId} value={a.accountId}>
                            {a.accountNumber} ({a.partyId}) · Avail{" "}
                            {fmtAsset(a.availableBalanceMinor, "USD")}
                          </option>
                        ))}
                      </select>
                    ) : (
                      <p
                        role="alert"
                        className="mt-1 rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-900"
                      >
                        No eligible USD deposit accounts found for customer{" "}
                        <span className="font-mono font-semibold">
                          {selectedContract?.partyId ?? "selected contract"}
                        </span>
                        . Open a USD Wadiah account for this customer or choose another payment channel.
                      </p>
                    )}
                  </div>
                )}

                {overduePaymentType === "TELLER" && (
                  <div>
                    <label
                      htmlFor="input-overdue-teller"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Open Teller Shift
                    </label>
                    <select
                      id="input-overdue-teller"
                      value={effectiveOverdueTellerId}
                      onChange={(e) =>
                        setOverdueTellerSessionId(e.target.value)
                      }
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                    >
                      {data.openTellerSessions.map((s) => (
                        <option key={s.sessionId} value={s.sessionId}>
                          {s.sessionId} · {s.tellerUserId}
                        </option>
                      ))}
                    </select>
                  </div>
                )}

                {overduePolicyMode === "TAZIR_CHARITY" ? (
                  <div className="rounded-lg border border-amber-200 bg-amber-50/70 p-3 space-y-2">
                    <div className="flex items-center justify-between gap-2 text-xs">
                      <span className="inline-flex items-center gap-1.5 font-bold text-amber-950">
                        <ShieldAlert className="h-3.5 w-3.5 text-amber-700" />
                        Shariah Solvency Hard Gate
                      </span>
                      <span className="rounded border border-amber-300 bg-white px-2 py-0.5 font-mono text-[10px] font-bold text-amber-900">
                        Debtor:{" "}
                        {selectedContractParty?.solvencyStatus ?? "UNKNOWN"}
                      </span>
                    </div>
                    <label className="flex items-start gap-2 text-xs text-amber-950">
                      <input
                        id="input-tazir-solvency-verified"
                        type="checkbox"
                        checked={tazirSolvencyVerified}
                        onChange={(e) =>
                          setTazirSolvencyVerified(e.target.checked)
                        }
                        className="mt-0.5 h-3.5 w-3.5 rounded border-amber-400 text-emerald-700"
                      />
                      <span>
                        <strong>I confirm debtor solvency verified</strong>{" "}
                        (wilful procrastination / Mumatalah). Unchecked requests
                        are strictly rejected with{" "}
                        <span className="font-mono font-semibold">
                          SOLVENCY_VERIFICATION_REQUIRED
                        </span>
                        .
                      </span>
                    </label>
                  </div>
                ) : (
                  <div className="grid grid-cols-1 gap-3 rounded-lg border border-slate-200 bg-slate-50 p-3 sm:grid-cols-2">
                    <div>
                      <label
                        htmlFor="input-tawidh-evidence"
                        className="block text-xs font-semibold text-slate-700"
                      >
                        Actual Cost Evidence Ref
                      </label>
                      <input
                        id="input-tawidh-evidence"
                        type="text"
                        value={tawidhEvidenceRef}
                        onChange={(e) => setTawidhEvidenceRef(e.target.value)}
                        placeholder="LEGAL-INV-2026-001"
                        className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs text-slate-900"
                      />
                    </div>
                    <div>
                      <label
                        htmlFor="input-tawidh-direct-cost"
                        className="block text-xs font-semibold text-slate-700"
                      >
                        Verified Direct Cost Cap (USD)
                      </label>
                      <input
                        id="input-tawidh-direct-cost"
                        type="text"
                        value={tawidhDirectCostStr}
                        onChange={(e) =>
                          setTawidhDirectCostStr(e.target.value)
                        }
                        placeholder="40.00"
                        className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs text-slate-900"
                      />
                    </div>
                    <label className="col-span-full flex items-center gap-2 text-xs text-slate-700">
                      <input
                        id="input-tawidh-collect-now"
                        type="checkbox"
                        checked={tawidhCollectImmediately}
                        onChange={(e) =>
                          setTawidhCollectImmediately(e.target.checked)
                        }
                        className="h-3.5 w-3.5 rounded border-slate-300 text-emerald-700"
                      />
                      <span>
                        Collect cash immediately (otherwise accrues to{" "}
                        <span className="font-mono">
                          TAWIDH_RECEIVABLE ({lb.tawidhReceivableGlCode || "1240"})
                        </span>
                        )
                      </span>
                    </label>
                  </div>
                )}

                <button
                  id="btn-apply-overdue"
                  type="submit"
                  disabled={
                    isPending ||
                    !selectedContract ||
                    (overduePaymentType === "DEPOSIT_AUTO" &&
                      selectedCustomerDeposits.length === 0)
                  }
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:cursor-not-allowed disabled:opacity-50"
                >
                  <ShieldAlert className="h-3.5 w-3.5" />
                  <span>
                    {isPending
                      ? "Enforcing Overdue Policy..."
                      : "Apply Overdue & Delinquency"}
                  </span>
                </button>
              </form>

              {/* Overdue Events Audit Trail */}
              <div className="mt-5">
                <div className="mb-2 flex items-center justify-between text-xs font-semibold text-slate-700">
                  <span>Overdue Events Audit ({selectedOverdueEvents.length})</span>
                  <span className="font-mono text-[11px] text-slate-400">
                    murabaha_overdue_events
                  </span>
                </div>
                <div className="overflow-x-auto rounded-lg border border-slate-200">
                  <table
                    data-testid="overdue-events-table"
                    className="min-w-full divide-y divide-slate-200 text-left font-mono text-[11px]"
                  >
                    <thead className="bg-slate-50 text-slate-500 uppercase">
                      <tr>
                        <th className="px-2.5 py-2">Event / JE</th>
                        <th className="px-2.5 py-2">Policy</th>
                        <th className="px-2.5 py-2 text-right">Amount</th>
                        <th className="px-2.5 py-2">Gate / Evidence</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-slate-100 bg-white">
                      {selectedOverdueEvents.length === 0 ? (
                        <tr>
                          <td
                            colSpan={4}
                            className="px-3 py-4 text-center font-sans text-slate-500"
                          >
                            No overdue policy events recorded for this contract.
                          </td>
                        </tr>
                      ) : (
                        selectedOverdueEvents.map((ev) => (
                          <tr key={ev.eventId}>
                            <td className="px-2.5 py-2 whitespace-nowrap">
                              <div className="font-bold text-slate-900">
                                {ev.eventId}
                              </div>
                              <div className="text-[10px] text-slate-500">
                                {ev.journalEntryId} · {ev.businessDate}
                              </div>
                            </td>
                            <td className="px-2.5 py-2 whitespace-nowrap font-semibold text-slate-800">
                              {ev.policyMode}
                            </td>
                            <td className="px-2.5 py-2 text-right font-bold tabular-nums">
                              {fmtAsset(ev.amountMinor, "USD")}
                            </td>
                            <td className="px-2.5 py-2 whitespace-nowrap text-slate-600">
                              {ev.policyMode === "TAZIR_CHARITY"
                                ? `Solvency=${String(ev.solvencyVerified)} (${ev.partySolvencyStatusSnapshot})`
                                : `Ref=${ev.actualCostEvidenceRef ?? "—"}`}
                            </td>
                          </tr>
                        ))
                      )}
                    </tbody>
                  </table>
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* TAB 6: PAR AGING, PROVISIONING, ZERO-RIBA RESCHEDULE, WRITE-OFF & RECOVERY (STEP 08C) */}
      {activeTab === "murabaha_par_recovery" && (
        <div className="space-y-6">
          {/* Risk, Provisioning & Recovery Control GL Strip */}
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
              <div className="text-xs font-medium text-slate-500">
                Loss Allowance ({cb.lossAllowanceGlCode || "1310"})
              </div>
              <div
                data-testid="mrb-gl-1310"
                className="mt-1.5 font-mono text-xl font-bold text-slate-900 tabular-nums"
              >
                {fmtAsset(cb.lossAllowanceMinor, "USD")}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                Contra-Asset (Credit-normal)
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
              <div className="text-xs font-medium text-slate-500">
                Provision Expense ({lb.provisionExpenseGlCode || "5110"})
              </div>
              <div
                data-testid="mrb-gl-5110"
                className="mt-1.5 font-mono text-xl font-bold text-slate-900 tabular-nums"
              >
                {fmtAsset(lb.provisionExpenseMinor, "USD")}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                Incremental PAR expense
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
              <div className="text-xs font-medium text-slate-500">
                Write-Off Expense ({lb.writeOffExpenseGlCode || "5120"})
              </div>
              <div
                data-testid="mrb-gl-5120"
                className="mt-1.5 font-mono text-xl font-bold text-rose-800 tabular-nums"
              >
                {fmtAsset(lb.writeOffExpenseMinor, "USD")}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                Direct shortfall beyond 1310
              </div>
            </div>

            <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
              <div className="text-xs font-medium text-slate-500">
                Bad Debt Recovery ({lb.badDebtRecoveryGlCode || "4240"})
              </div>
              <div
                data-testid="mrb-gl-4240"
                className="mt-1.5 font-mono text-xl font-bold text-emerald-800 tabular-nums"
              >
                {fmtAsset(lb.badDebtRecoveryMinor, "USD")}
              </div>
              <div className="mt-0.5 font-mono text-[11px] text-slate-500">
                Post-write-off principal recovered
              </div>
            </div>
          </div>

          {/* Contract Selector & Risk Telemetry Bar */}
          <div className="rounded-lg border border-[#dee2e6] bg-white p-4">
            <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
              <div className="min-w-0 flex-1">
                <label
                  htmlFor="select-par-contract"
                  className="block text-xs font-semibold text-slate-700"
                >
                  Select Murabaha Contract for PAR / Reschedule / Write-Off /
                  Recovery
                </label>
                <select
                  id="select-par-contract"
                  value={effectiveContractId}
                  onChange={(e) => setSelectedContractId(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-3 py-2 font-mono text-xs text-slate-900"
                >
                  {data.contracts.map((c) => (
                    <option key={c.contractId} value={c.contractId}>
                      {c.contractNumber} · {c.partyId} · {c.status} ·{" "}
                      {c.parBucket} ({c.daysPastDue} DPD) · Rem P{" "}
                      {fmtAsset(c.outstandingPrincipalMinor, "USD")}
                    </option>
                  ))}
                </select>
              </div>
              {selectedContract && (
                <div className="grid grid-cols-2 gap-3 rounded-lg border border-slate-200 bg-slate-50 px-3.5 py-2 font-mono text-xs sm:grid-cols-4">
                  <div>
                    <div className="text-[10px] text-slate-500 uppercase">
                      Status
                    </div>
                    <div
                      data-testid="par-contract-status"
                      className="font-bold text-slate-900"
                    >
                      {selectedContract.status}
                    </div>
                  </div>
                  <div>
                    <div className="text-[10px] text-slate-500 uppercase">
                      PAR / DPD
                    </div>
                    <div
                      data-testid="par-contract-bucket"
                      className="font-bold text-amber-800"
                    >
                      {selectedContract.parBucket} ({selectedContract.daysPastDue}
                      d)
                    </div>
                  </div>
                  <div>
                    <div className="text-[10px] text-slate-500 uppercase">
                      Allowance
                    </div>
                    <div
                      data-testid="par-contract-allowance"
                      className="font-bold text-slate-900 tabular-nums"
                    >
                      {fmtAsset(selectedContract.currentAllowanceMinor, "USD")}
                    </div>
                  </div>
                  <div>
                    <div className="text-[10px] text-slate-500 uppercase">
                      WO / Recov
                    </div>
                    <div className="font-bold text-slate-900 tabular-nums">
                      {fmtAsset(selectedContract.writtenOffPrincipalMinor, "USD")}{" "}
                      / {fmtAsset(selectedContract.recoveredPrincipalMinor, "USD")}
                    </div>
                  </div>
                </div>
              )}
            </div>
          </div>

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
            {/* Card A: PAR Aging & Incremental Provisioning */}
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 space-y-4">
              <div className="border-b border-slate-100 pb-3">
                <div className="flex items-center justify-between">
                  <h2 className="text-sm font-bold text-slate-900">
                    PAR Aging &amp; Provisioning
                  </h2>
                </div>
                <p className="mt-1 text-xs text-slate-500">
                  Evaluates overdue installments &amp; posts incremental delta to{" "}
                  {lb.provisionExpenseGlCode || "5110"} /{" "}
                  {cb.lossAllowanceGlCode || "1310"}.
                </p>
              </div>

              <div className="rounded-lg border border-slate-200 bg-slate-50 p-3 font-mono text-[11px] text-slate-700 space-y-1">
                <div className="font-semibold text-slate-900">
                  Standard PAR Provisioning Buckets:
                </div>
                <div className="flex justify-between">
                  <span>CURRENT (0 DPD)</span>
                  <span>0% (0 bps)</span>
                </div>
                <div className="flex justify-between">
                  <span>PAR_1_30 (1–30 DPD)</span>
                  <span>5% (500 bps)</span>
                </div>
                <div className="flex justify-between">
                  <span>PAR_31_60 (31–60 DPD)</span>
                  <span>25% (2500 bps)</span>
                </div>
                <div className="flex justify-between">
                  <span>PAR_61_90 (61–90 DPD)</span>
                  <span>50% (5000 bps)</span>
                </div>
                <div className="flex justify-between">
                  <span>PAR_90_PLUS (&gt; 90 DPD)</span>
                  <span>100% (10000 bps)</span>
                </div>
              </div>

              <button
                id="btn-provision-par"
                type="button"
                disabled={isPending || !selectedContract}
                onClick={handleProvisionPar}
                className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:opacity-50"
              >
                <TrendingDown className="h-3.5 w-3.5" />
                <span>
                  {isPending
                    ? "Evaluating PAR..."
                    : "Post PAR Provision"}
                </span>
              </button>
            </div>

            {/* Card B: Zero-Riba Rescheduling (4-Eyes Checker Gated) */}
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 space-y-4">
              <div className="border-b border-slate-100 pb-3">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="text-sm font-bold text-slate-900">
                    Zero-Riba Rescheduling
                  </h2>
                  <span className="rounded border border-amber-300 bg-amber-50 px-1.5 py-0.5 font-mono text-[10px] font-bold text-amber-900">
                    4-EYES REQUIRED
                  </span>
                </div>
                <p className="mt-1 text-xs text-slate-500">
                  Extends tenor preserving exact remaining Principal + Margin
                  with ZERO added profit and ZERO GL entry.
                </p>
              </div>

              <form onSubmit={handleReschedule} className="space-y-3">
                <div className="grid grid-cols-2 gap-2.5">
                  <div>
                    <label
                      htmlFor="input-resched-count"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      New Installments
                    </label>
                    <input
                      id="input-resched-count"
                      type="number"
                      min={1}
                      max={360}
                      value={reschedCount}
                      onChange={(e) => setReschedCount(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono text-xs text-slate-900"
                    />
                  </div>
                  <div>
                    <label
                      htmlFor="input-resched-first-due"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      New First Due Date
                    </label>
                    <input
                      id="input-resched-first-due"
                      type="date"
                      value={reschedFirstDueDate}
                      onChange={(e) => setReschedFirstDueDate(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-2.5 py-2 font-mono text-xs text-slate-900"
                    />
                  </div>
                </div>

                <div>
                  <label
                    htmlFor="input-resched-reason"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Reschedule Justification
                  </label>
                  <input
                    id="input-resched-reason"
                    type="text"
                    value={reschedReason}
                    onChange={(e) => setReschedReason(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 px-2.5 py-2 text-xs text-slate-900"
                  />
                </div>

                <button
                  id="btn-reschedule-murabaha"
                  type="submit"
                  disabled={isPending || !selectedContract}
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2.5 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:opacity-50"
                >
                  <Calendar className="h-3.5 w-3.5" />
                  <span>
                    {isPending
                      ? "Staging Reschedule..."
                      : "Reschedule Contract"}
                  </span>
                </button>
              </form>
            </div>

            {/* Card C: Write-Off (4-Eyes) & Post-Write-Off Recovery */}
            <div className="rounded-lg border border-[#dee2e6] bg-white p-5 space-y-5">
              <form onSubmit={handleWriteOff} className="space-y-3">
                <div className="border-b border-slate-100 pb-2.5">
                  <div className="flex items-center justify-between gap-2">
                    <h2 className="text-sm font-bold text-slate-900">
                      Contract Write-Off
                    </h2>
                    <span className="rounded border border-rose-300 bg-rose-50 px-1.5 py-0.5 font-mono text-[10px] font-bold text-rose-900">
                      4-EYES REQUIRED
                    </span>
                  </div>
                  <p className="mt-1 text-xs text-slate-500">
                    Cancels unaccrued margin, consumes{" "}
                    {cb.lossAllowanceGlCode || "1310"} first, expenses shortfall
                    to {lb.writeOffExpenseGlCode || "5120"}.
                  </p>
                </div>

                <div>
                  <label
                    htmlFor="input-writeoff-reason"
                    className="block text-xs font-semibold text-slate-700"
                  >
                    Write-Off Reason
                  </label>
                  <input
                    id="input-writeoff-reason"
                    type="text"
                    value={writeOffReason}
                    onChange={(e) => setWriteOffReason(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-300 px-2.5 py-2 text-xs text-slate-900"
                  />
                </div>

                <button
                  id="btn-writeoff-murabaha"
                  type="submit"
                  disabled={isPending || !selectedContract}
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-rose-700 px-4 py-2 text-xs font-semibold text-white hover:bg-rose-800 disabled:opacity-50"
                >
                  <FileWarning className="h-3.5 w-3.5" />
                  <span>
                    {isPending
                      ? "Staging Write-Off..."
                      : "Execute Write-Off"}
                  </span>
                </button>
              </form>

              <form
                onSubmit={handleRecoverWriteOff}
                className="space-y-3 border-t border-[#dee2e6] pt-4"
              >
                <div className="flex items-center justify-between">
                  <h3 className="text-xs font-bold text-slate-900 uppercase">
                    Post-Write-Off Recovery (4240)
                  </h3>
                </div>

                <div className="grid grid-cols-2 gap-2.5">
                  <div>
                    <label
                      htmlFor="input-recovery-amount"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Recovery (USD)
                    </label>
                    <input
                      id="input-recovery-amount"
                      type="text"
                      value={recoveryAmountStr}
                      onChange={(e) => setRecoveryAmountStr(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-300 px-2.5 py-1.5 font-mono text-xs text-slate-900"
                    />
                  </div>
                  <div>
                    <label
                      htmlFor="input-recovery-channel"
                      className="block text-xs font-semibold text-slate-700"
                    >
                      Channel
                    </label>
                    <select
                      id="input-recovery-channel"
                      value={recoveryPaymentType}
                      onChange={(e) =>
                        setRecoveryPaymentType(
                          e.target.value as PaymentChannelOption
                        )
                      }
                      className="mt-1 w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs text-slate-900"
                    >
                      <option value="VAULT">VAULT (1110)</option>
                      <option value="WIRE">WIRE (1140)</option>
                      <option value="TELLER">TELLER (1120)</option>
                      <option value="DEPOSIT_AUTO">DEPOSIT_AUTO (2110)</option>
                    </select>
                  </div>
                </div>

                {recoveryPaymentType === "DEPOSIT_AUTO" && (
                  <div>
                    <label
                      htmlFor="input-recovery-account"
                      className="mb-1 block text-xs font-semibold text-slate-700"
                    >
                      Customer Deposit Account
                    </label>
                    {selectedCustomerDeposits.length > 0 ? (
                      <select
                        id="input-recovery-account"
                        value={effectiveRecoveryAccountId}
                        onChange={(e) => setRecoveryAccountId(e.target.value)}
                        className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs text-slate-900"
                      >
                        {selectedCustomerDeposits.map((a) => (
                          <option key={a.accountId} value={a.accountId}>
                            {a.accountNumber} ({a.partyId})
                          </option>
                        ))}
                      </select>
                    ) : (
                      <p
                        role="alert"
                        className="rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-900"
                      >
                        No eligible USD deposit accounts found for customer{" "}
                        <span className="font-mono font-semibold">
                          {selectedContract?.partyId ?? "selected contract"}
                        </span>
                        . Open a USD Wadiah account for this customer or choose another payment channel.
                      </p>
                    )}
                  </div>
                )}

                {recoveryPaymentType === "TELLER" && (
                  <select
                    id="input-recovery-teller"
                    aria-label="Recovery teller session"
                    value={effectiveRecoveryTellerId}
                    onChange={(e) => setRecoveryTellerSessionId(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 font-mono text-xs text-slate-900"
                  >
                    {data.openTellerSessions.map((s) => (
                      <option key={s.sessionId} value={s.sessionId}>
                        {s.sessionId} ({s.tellerUserId})
                      </option>
                    ))}
                  </select>
                )}

                <input
                  id="input-recovery-note"
                  type="text"
                  aria-label="Write-off recovery note"
                  value={recoveryNote}
                  onChange={(e) => setRecoveryNote(e.target.value)}
                  className="w-full rounded-lg border border-slate-300 px-2.5 py-1.5 text-xs text-slate-900"
                />

                <button
                  id="btn-recover-writeoff"
                  type="submit"
                  disabled={
                    isPending ||
                    !selectedContract ||
                    (recoveryPaymentType === "DEPOSIT_AUTO" &&
                      selectedCustomerDeposits.length === 0)
                  }
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[#0F4C3A] px-4 py-2 text-xs font-semibold text-white hover:bg-[#0A3629] disabled:cursor-not-allowed disabled:opacity-50"
                >
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  <span>
                    {isPending
                      ? "Posting Recovery..."
                      : "Post Write-Off Recovery"}
                  </span>
                </button>
              </form>
            </div>
          </div>
        </div>
      )}

      {activeTab === "salam_advance_delivery" && (
        <SalamWorkbenchPanel
          officeId={data.officeId}
          businessDate={data.businessDate}
          defaultMaturityDate={data.defaultSalamMaturityDate}
          salamContracts={data.salamContracts}
          salamDeliveries={data.salamDeliveries}
          salamControlBalances={data.salamControlBalances}
          eligibleSellers={data.eligibleSalamSellers}
          depositAccounts={data.depositAccounts}
          onRefresh={() => refreshData()}
          onFeedback={setFeedback}
          hideSummaryHeader
        />
      )}

      {activeTab === "salam_lifecycle" && (
        <SalamLifecyclePanel
          officeId={data.officeId}
          businessDate={data.businessDate}
          salamContracts={data.salamContracts}
          salamSpotSales={data.salamSpotSales}
          salamControlBalances={data.salamControlBalances}
          salamPartBBalances={data.salamPartBBalances}
          inventoryLots={data.inventoryLots}
          eligibleBuyers={data.eligibleSalamSellers}
          depositAccounts={data.depositAccounts}
          onRefresh={() => refreshData()}
          onFeedback={setFeedback}
          hideSummaryHeader
        />
      )}

      {/* @SLOT:CONTRACTS_TABS_PANELS */}
      </div>
    </div>
  );
}
