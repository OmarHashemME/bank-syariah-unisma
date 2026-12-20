"use client";

import { useMemo, useRef, useState, useTransition } from "react";
import {
  AlertTriangle,
  ArrowRight,
  BookOpen,
  CheckCircle2,
  ChevronDown,
  ChevronRight,
  Database,
  FilePlus2,
  LayoutDashboard,
  Pencil,
  Plus,
  RotateCcw,
  Search,
  Trash2,
  X,
} from "lucide-react";
import { formatMinor, parseMinor, type AssetCode } from "@/lib/money";
import {
  AssetUnitBadge,
  ControlPanel,
  StatusBadge,
  useSyncAppSubMenu,
} from "@/components/odoo-kit";
import {
  createAccountingRuleAction,
  createGlAccountAction,
  expandAccountingRuleAction,
  getLedgerWorkbenchDataAction,
  postManualJournalAction,
  reverseJournalEntryAction,
  seedCanonicalCoaAction,
  toggleAccountingRuleAction,
  updateGlAccountAction,
} from "./actions";

type GlClassification =
  | "ASSET"
  | "LIABILITY"
  | "EQUITY_AND_TEMP_SYIRKAH"
  | "INCOME"
  | "EXPENSE"
  | "OFF_BALANCE_MEMO";

type GlUsage = "HEADER" | "DETAIL";
type NormalSide = "DEBIT" | "CREDIT";
type JournalSide = "DEBIT" | "CREDIT";
type AllowedAssetSpec = AssetCode | "*";

export interface SerializedCoaRollupNode {
  glCode: string;
  name: string;
  parentId: string | null;
  classification: GlClassification;
  usage: GlUsage;
  normalSide: NormalSide;
  manualEntriesAllowed: boolean;
  disabled: boolean;
  allowedAssets: AllowedAssetSpec[];
  tagCode: string | null;
  ownBalanceMinor: string;
  rolledUpBalanceMinor: string;
  children: SerializedCoaRollupNode[];
}

export interface SerializedGlAccount {
  glCode: string;
  name: string;
  parentId: string | null;
  classification: GlClassification;
  usage: GlUsage;
  normalSide: NormalSide;
  manualEntriesAllowed: boolean;
  disabled: boolean;
  allowedAssets: AllowedAssetSpec[];
  tagCode: string | null;
  description: string | null;
  version: number;
  createdAtIso: string;
  updatedAtIso: string;
}

export interface SerializedJournalLeg {
  lineNo: number;
  glCode: string;
  glName: string;
  assetCode: AssetCode;
  side: JournalSide;
  amountMinor: string;
  memo: string | null;
}

export interface SerializedJournalEntry {
  entryId: string;
  idempotencyKey: string;
  officeId: string;
  effectiveDate: string;
  postedAtIso: string;
  postedByActorId: string;
  sourceModule: string;
  sourceEntityId: string | null;
  commandId: string | null;
  accountingRuleId: string | null;
  isManual: boolean;
  description: string;
  status: "POSTED" | "REVERSED";
  reversesTransactionId: string | null;
  reversedByTransactionId: string | null;
  reversedAtIso: string | null;
  assetTotals: Record<string, { debitMinor: string; creditMinor: string }>;
  legs: SerializedJournalLeg[];
  version: number;
}

export interface SerializedAccountingRule {
  ruleId: string;
  name: string;
  officeId: string | null;
  debitGlCode: string | null;
  debitTagCode: string | null;
  allowMultipleDebits: boolean;
  creditGlCode: string | null;
  creditTagCode: string | null;
  allowMultipleCredits: boolean;
  description: string | null;
  disabled: boolean;
  version: number;
  createdAtIso: string;
}

export interface InitialLedgerWorkbenchState {
  officeId: string;
  businessDate: string;
  epochId: string;
  assetCode: AssetCode;
  totalAccounts: number;
  headerCount: number;
  detailCount: number;
  tree: SerializedCoaRollupNode[];
  accounts: SerializedGlAccount[];
  journals: SerializedJournalEntry[];
  rules: SerializedAccountingRule[];
  loadError: string | null;
}

interface DraftLegRow {
  id: string;
  glCode: string;
  assetCode: AssetCode;
  side: JournalSide;
  amountDecimal: string;
  memo: string;
}

type WorkbenchTab = "OVERVIEW" | "COA" | "POSTER" | "REGISTER";

const CLASSIFICATIONS: readonly GlClassification[] = [
  "ASSET",
  "LIABILITY",
  "EQUITY_AND_TEMP_SYIRKAH",
  "INCOME",
  "EXPENSE",
  "OFF_BALANCE_MEMO",
];

function collectHeaderCodes(nodes: readonly SerializedCoaRollupNode[]): string[] {
  const result: string[] = [];
  for (const n of nodes) {
    if (n.usage === "HEADER") result.push(n.glCode);
    if (n.children.length > 0) {
      result.push(...collectHeaderCodes(n.children));
    }
  }
  return result;
}

function flattenTree(
  nodes: readonly SerializedCoaRollupNode[],
  expanded: ReadonlySet<string>,
  searchQuery: string,
  depth = 0
): Array<{ node: SerializedCoaRollupNode; depth: number }> {
  const query = searchQuery.trim().toLowerCase();
  const rows: Array<{ node: SerializedCoaRollupNode; depth: number }> = [];

  for (const node of nodes) {
    if (query.length > 0) {
      const childRows = flattenTree(node.children, expanded, searchQuery, depth + 1);
      const selfMatches =
        node.glCode.toLowerCase().includes(query) ||
        node.name.toLowerCase().includes(query) ||
        (node.tagCode ?? "").toLowerCase().includes(query);
      if (selfMatches || childRows.length > 0) {
        rows.push({ node, depth });
        rows.push(...childRows);
      }
    } else {
      rows.push({ node, depth });
      if (node.children.length > 0 && expanded.has(node.glCode)) {
        rows.push(...flattenTree(node.children, expanded, searchQuery, depth + 1));
      }
    }
  }

  return rows;
}

export function LedgerWorkbench({
  initialState,
}: {
  initialState: InitialLedgerWorkbenchState;
}) {
  const inFlightRef = useRef(false);
  const [isPending, startTransition] = useTransition();

  const [state, setState] = useState<InitialLedgerWorkbenchState>(initialState);
  const [activeTab, setActiveTab] = useState<WorkbenchTab>("OVERVIEW");
  useSyncAppSubMenu(activeTab, setActiveTab);
  const [feedback, setFeedback] = useState<{
    type: "success" | "error";
    code?: string;
    message: string;
  } | null>(
    initialState.loadError
      ? { type: "error", message: initialState.loadError }
      : null
  );

  // COA Tree UI state
  const [coaSearch, setCoaSearch] = useState("");
  const [expandedCodes, setExpandedCodes] = useState<Set<string>>(
    () => new Set(collectHeaderCodes(initialState.tree))
  );

  // Account Modal state (Create or Edit)
  const [accountModalMode, setAccountModalMode] = useState<
    "CLOSED" | "CREATE" | "EDIT"
  >("CLOSED");
  const [accForm, setAccForm] = useState<{
    glCode: string;
    name: string;
    parentId: string;
    classification: GlClassification;
    usage: GlUsage;
    normalSide: NormalSide;
    manualEntriesAllowed: boolean;
    disabled: boolean;
    allowedAssetsText: string;
    tagCode: string;
    description: string;
  }>({
    glCode: "",
    name: "",
    parentId: "1100",
    classification: "ASSET",
    usage: "DETAIL",
    normalSide: "DEBIT",
    manualEntriesAllowed: true,
    disabled: false,
    allowedAssetsText: "USD",
    tagCode: "",
    description: "",
  });

  // Manual Journal Poster state
  const [selectedRuleId, setSelectedRuleId] = useState<string>("");
  const [ruleHint, setRuleHint] = useState<string | null>(null);
  const [effectiveDate, setEffectiveDate] = useState(initialState.businessDate);
  const [journalDesc, setJournalDesc] = useState(
    "Capital reserve funding via correspondent bank"
  );
  const [draftLegs, setDraftLegs] = useState<DraftLegRow[]>([
    {
      id: "leg-1",
      glCode: "1140",
      assetCode: "USD",
      side: "DEBIT",
      amountDecimal: "10000.00",
      memo: "Correspondent funding inflow",
    },
    {
      id: "leg-2",
      glCode: "3220",
      assetCode: "USD",
      side: "CREDIT",
      amountDecimal: "10000.00",
      memo: "Statutory capital reserve credit",
    },
  ]);

  // Accounting Rule Create Form state
  const [ruleForm, setRuleForm] = useState({
    ruleId: "",
    name: "",
    debitGlCode: "1140",
    debitTagCode: "",
    creditGlCode: "3220",
    creditTagCode: "",
    allowMultipleDebits: false,
    allowMultipleCredits: false,
    description: "",
  });

  // Journal Register state
  const [expandedJournalId, setExpandedJournalId] = useState<string | null>(
    null
  );
  const [reverseTargetId, setReverseTargetId] = useState<string | null>(null);
  const [reverseReason, setReverseReason] = useState("Operational correction");

  const headerAccounts = useMemo(
    () => state.accounts.filter((a) => a.usage === "HEADER"),
    [state.accounts]
  );

  const manualDetailAccounts = useMemo(
    () =>
      state.accounts.filter(
        (a) => a.usage === "DETAIL" && !a.disabled && a.manualEntriesAllowed
      ),
    [state.accounts]
  );

  const allActiveDetailAccounts = useMemo(
    () => state.accounts.filter((a) => a.usage === "DETAIL" && !a.disabled),
    [state.accounts]
  );

  const flattenedCoa = useMemo(
    () => flattenTree(state.tree, expandedCodes, coaSearch),
    [coaSearch, expandedCodes, state.tree]
  );

  // Live per-asset DR/CR preview (strictly BigInt via parseMinor — zero floats!)
  const draftBalanceSummary = useMemo(() => {
    const totals = new Map<
      AssetCode,
      { debit: bigint; credit: bigint; valid: boolean }
    >();
    let parseError: string | null = null;

    for (const row of draftLegs) {
      const entry = totals.get(row.assetCode) ?? {
        debit: 0n,
        credit: 0n,
        valid: true,
      };
      try {
        const minor = parseMinor(row.amountDecimal || "0", row.assetCode);
        if (minor <= 0n) {
          parseError = `Leg ${row.glCode || "?"} amount must be > 0.`;
          entry.valid = false;
        } else if (row.side === "DEBIT") {
          entry.debit += minor;
        } else {
          entry.credit += minor;
        }
      } catch (err: unknown) {
        parseError =
          err instanceof Error ? err.message : "Invalid decimal amount.";
        entry.valid = false;
      }
      totals.set(row.assetCode, entry);
    }

    const perAsset = Array.from(totals.entries()).map(([asset, agg]) => ({
      asset,
      debit: agg.debit,
      credit: agg.credit,
      balanced: agg.valid && agg.debit > 0n && agg.debit === agg.credit,
    }));

    const allBalanced =
      !parseError &&
      draftLegs.length >= 2 &&
      perAsset.length > 0 &&
      perAsset.every((p) => p.balanced);

    return { perAsset, parseError, allBalanced };
  }, [draftLegs]);

  const reloadWorkbench = (nextAsset: AssetCode = state.assetCode) => {
    startTransition(async () => {
      try {
        const res = await getLedgerWorkbenchDataAction(nextAsset);
        if (res.ok) {
          const d = res.data as unknown as Omit<
            InitialLedgerWorkbenchState,
            "loadError"
          >;
          setState({ ...d, loadError: null });
          setExpandedCodes((prev) =>
            prev.size === 0 ? new Set(collectHeaderCodes(d.tree)) : prev
          );
        } else {
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error while refreshing ledger workbench: ${err.message}`
              : "Network/server error while refreshing ledger workbench.",
        });
      }
    });
  };

  const handleSeedCoa = () => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await seedCanonicalCoaAction();
        if (res.ok) {
          const refresh = await getLedgerWorkbenchDataAction(state.assetCode);
          if (refresh.ok) {
            const d = refresh.data as unknown as Omit<
              InitialLedgerWorkbenchState,
              "loadError"
            >;
            setState({ ...d, loadError: null });
            setExpandedCodes(new Set(collectHeaderCodes(d.tree)));
          } else {
            setFeedback({
              type: "error",
              code: refresh.code,
              message: refresh.message,
            });
            return;
          }
          setFeedback({
            type: "success",
            message: `Canonical COA ready: ${res.data.totalCount} accounts (${res.data.headerCount} HEADER, ${res.data.detailCount} DETAIL; ${res.data.seededCount} newly created, ${res.data.existingCount} existing).`,
          });
        } else {
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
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

  const handleAssetChange = (asset: AssetCode) => {
    setFeedback(null);
    reloadWorkbench(asset);
  };

  const toggleExpand = (glCode: string) => {
    setExpandedCodes((prev) => {
      const next = new Set(prev);
      if (next.has(glCode)) next.delete(glCode);
      else next.add(glCode);
      return next;
    });
  };

  const openCreateAccountModal = () => {
    setAccForm({
      glCode: "",
      name: "",
      parentId: headerAccounts[0]?.glCode ?? "",
      classification: headerAccounts[0]?.classification ?? "ASSET",
      usage: "DETAIL",
      normalSide: "DEBIT",
      manualEntriesAllowed: true,
      disabled: false,
      allowedAssetsText: "USD",
      tagCode: "",
      description: "",
    });
    setAccountModalMode("CREATE");
  };

  const openEditAccountModal = (acc: SerializedGlAccount) => {
    setAccForm({
      glCode: acc.glCode,
      name: acc.name,
      parentId: acc.parentId ?? "",
      classification: acc.classification,
      usage: acc.usage,
      normalSide: acc.normalSide,
      manualEntriesAllowed: acc.manualEntriesAllowed,
      disabled: acc.disabled,
      allowedAssetsText: acc.allowedAssets.join(","),
      tagCode: acc.tagCode ?? "",
      description: acc.description ?? "",
    });
    setAccountModalMode("EDIT");
  };

  const handleSubmitAccountModal = (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    const parsedAssets = accForm.allowedAssetsText
      .split(",")
      .map((s) => s.trim())
      .filter((s): s is AllowedAssetSpec =>
        ["USD", "GOLD_G", "SPEC_UNIT", "*"].includes(s)
      );

    if (inFlightRef.current) return;
    inFlightRef.current = true;
    startTransition(async () => {
      try {
        const res =
          accountModalMode === "CREATE"
            ? await createGlAccountAction({
                glCode: accForm.glCode,
                name: accForm.name,
                parentId: accForm.parentId || null,
                classification: accForm.classification,
                usage: accForm.usage,
                normalSide: accForm.normalSide,
                manualEntriesAllowed:
                  accForm.usage === "HEADER"
                    ? false
                    : accForm.manualEntriesAllowed,
                allowedAssets: parsedAssets.length > 0 ? parsedAssets : ["USD"],
                tagCode: accForm.tagCode || null,
                description: accForm.description || null,
                idempotencyKey: crypto.randomUUID(),
              })
            : await updateGlAccountAction({
                glCode: accForm.glCode,
                name: accForm.name,
                parentId: accForm.parentId || null,
                usage: accForm.usage,
                manualEntriesAllowed:
                  accForm.usage === "HEADER"
                    ? false
                    : accForm.manualEntriesAllowed,
                disabled: accForm.disabled,
                allowedAssets: parsedAssets.length > 0 ? parsedAssets : ["USD"],
                tagCode: accForm.tagCode || null,
                description: accForm.description || null,
                idempotencyKey: crypto.randomUUID(),
              });

        if (res.ok) {
          setAccountModalMode("CLOSED");
          setFeedback({
            type: "success",
            message:
              res.data.status === "AWAITING_APPROVAL"
                ? `Command ${res.data.commandId} staged as AWAITING_APPROVAL in Governance & COB.`
                : `Saved GL account ${res.data.account?.glCode ?? accForm.glCode} — ${res.data.account?.name ?? accForm.name} (${res.data.commandId}).`,
          });
          reloadWorkbench(state.assetCode);
        } else {
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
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

  const handleApplyRuleSelection = (ruleId: string) => {
    setSelectedRuleId(ruleId);
    setRuleHint(null);
    if (!ruleId) return;

    startTransition(async () => {
      try {
        const res = await expandAccountingRuleAction(ruleId);
        if (res.ok) {
          const { rule, eligibleDebitAccounts, eligibleCreditAccounts } =
            res.data;
          const firstDebit =
            rule.debitGlCode ?? eligibleDebitAccounts[0]?.glCode ?? "1140";
          const firstCredit =
            rule.creditGlCode ?? eligibleCreditAccounts[0]?.glCode ?? "3220";

          setDraftLegs([
            {
              id: `rule-dr-${Date.now()}`,
              glCode: firstDebit,
              assetCode: "USD",
              side: "DEBIT",
              amountDecimal: "1000.00",
              memo: `Rule ${rule.ruleId} debit`,
            },
            {
              id: `rule-cr-${Date.now()}`,
              glCode: firstCredit,
              assetCode: "USD",
              side: "CREDIT",
              amountDecimal: "1000.00",
              memo: `Rule ${rule.ruleId} credit`,
            },
          ]);
          setRuleHint(
            `Active rule "${rule.name}": DR ${
              rule.debitGlCode ?? `tag:${rule.debitTagCode}`
            } (${eligibleDebitAccounts.length} eligible) / CR ${
              rule.creditGlCode ?? `tag:${rule.creditTagCode}`
            } (${eligibleCreditAccounts.length} eligible).`
          );
        } else {
          setFeedback({ type: "error", code: res.code, message: res.message });
        }
      } catch (err: unknown) {
        setFeedback({
          type: "error",
          code: "NETWORK_ERROR",
          message:
            err instanceof Error
              ? `Network/server error expanding rule: ${err.message}`
              : "Network/server error — refresh before retrying.",
        });
      }
    });
  };

  const loadTwoLegPreset = () => {
    setSelectedRuleId("");
    setRuleHint(null);
    setJournalDesc("Capital reserve funding via correspondent bank");
    setDraftLegs([
      {
        id: "preset2-1",
        glCode: "1140",
        assetCode: "USD",
        side: "DEBIT",
        amountDecimal: "10000.00",
        memo: "Correspondent funding inflow",
      },
      {
        id: "preset2-2",
        glCode: "3220",
        assetCode: "USD",
        side: "CREDIT",
        amountDecimal: "10000.00",
        memo: "Statutory capital reserve credit",
      },
    ]);
  };

  const loadSevenLegPreset = () => {
    setSelectedRuleId("");
    setRuleHint(null);
    setJournalDesc("7-Leg Multi-Account Operational & Fixed Asset Allocation");
    setDraftLegs([
      {
        id: "preset7-1",
        glCode: "1130",
        assetCode: "USD",
        side: "DEBIT",
        amountDecimal: "2500.00",
        memo: "Central bank reserve sweep",
      },
      {
        id: "preset7-2",
        glCode: "1140",
        assetCode: "USD",
        side: "DEBIT",
        amountDecimal: "1500.00",
        memo: "Correspondent clearing allocation",
      },
      {
        id: "preset7-3",
        glCode: "1510",
        assetCode: "USD",
        side: "DEBIT",
        amountDecimal: "4000.00",
        memo: "Branch terminal infrastructure",
      },
      {
        id: "preset7-4",
        glCode: "5230",
        assetCode: "USD",
        side: "DEBIT",
        amountDecimal: "1000.00",
        memo: "Operating setup expense",
      },
      {
        id: "preset7-5",
        glCode: "1320",
        assetCode: "USD",
        side: "CREDIT",
        amountDecimal: "500.00",
        memo: "Accumulated depreciation contra-asset",
      },
      {
        id: "preset7-6",
        glCode: "2220",
        assetCode: "USD",
        side: "CREDIT",
        amountDecimal: "1500.00",
        memo: "Accrued withholding tax payable",
      },
      {
        id: "preset7-7",
        glCode: "3220",
        assetCode: "USD",
        side: "CREDIT",
        amountDecimal: "7000.00",
        memo: "General capital reserve funding",
      },
    ]);
  };

  const addDraftLeg = () => {
    setDraftLegs((prev) => [
      ...prev,
      {
        id: `leg-${Date.now()}-${prev.length}`,
        glCode: manualDetailAccounts[0]?.glCode ?? "1140",
        assetCode: "USD",
        side: prev.length % 2 === 0 ? "DEBIT" : "CREDIT",
        amountDecimal: "0.00",
        memo: "",
      },
    ]);
  };

  const removeDraftLeg = (id: string) => {
    setDraftLegs((prev) => (prev.length > 2 ? prev.filter((l) => l.id !== id) : prev));
  };

  const updateDraftLeg = (id: string, patch: Partial<DraftLegRow>) => {
    setDraftLegs((prev) =>
      prev.map((l) => (l.id === id ? { ...l, ...patch } : l))
    );
  };

  const handlePostJournal = (e: React.FormEvent) => {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);

    startTransition(async () => {
      try {
        const res = await postManualJournalAction({
          description: journalDesc,
          effectiveDate,
          accountingRuleId: selectedRuleId || null,
          idempotencyKey: crypto.randomUUID(),
          legs: draftLegs.map((l) => ({
            glCode: l.glCode,
            assetCode: l.assetCode,
            side: l.side,
            amountDecimal: l.amountDecimal,
            memo: l.memo,
          })),
        });

        if (res.ok) {
          if (res.data.status === "AWAITING_APPROVAL") {
            setFeedback({
              type: "success",
              message: `Command ${res.data.commandId} staged as AWAITING_APPROVAL (4-eyes Maker-Checker gate). Approve as Checker in Governance & COB.`,
            });
          } else {
            setFeedback({
              type: "success",
              message: `Posted journal entry ${res.data.entryId ?? res.data.commandId} cleanly across ${draftLegs.length} legs.`,
            });
            setActiveTab("REGISTER");
          }
          reloadWorkbench(state.assetCode);
        } else {
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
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

  const handleCreateRule = (e: React.FormEvent) => {
    e.preventDefault();
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await createAccountingRuleAction({
          ruleId: ruleForm.ruleId || undefined,
          name: ruleForm.name,
          debitGlCode: ruleForm.debitGlCode || null,
          debitTagCode: ruleForm.debitTagCode || null,
          creditGlCode: ruleForm.creditGlCode || null,
          creditTagCode: ruleForm.creditTagCode || null,
          allowMultipleDebits: ruleForm.allowMultipleDebits,
          allowMultipleCredits: ruleForm.allowMultipleCredits,
          description: ruleForm.description || null,
          idempotencyKey: crypto.randomUUID(),
        });

        if (res.ok) {
          setFeedback({
            type: "success",
            message:
              res.data.status === "AWAITING_APPROVAL"
                ? `Command ${res.data.commandId} staged as AWAITING_APPROVAL in Governance & COB.`
                : `Created accounting rule ${res.data.rule?.ruleId ?? res.data.commandId} (${res.data.rule?.name ?? ruleForm.name}).`,
          });
          setRuleForm({
            ruleId: "",
            name: "",
            debitGlCode: "1140",
            debitTagCode: "",
            creditGlCode: "3220",
            creditTagCode: "",
            allowMultipleDebits: false,
            allowMultipleCredits: false,
            description: "",
          });
          reloadWorkbench(state.assetCode);
        } else {
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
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

  const handleToggleRule = (ruleId: string, disabled: boolean) => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await toggleAccountingRuleAction(
          ruleId,
          disabled,
          crypto.randomUUID()
        );
        if (res.ok) {
          reloadWorkbench(state.assetCode);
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

  const handleConfirmMirrorReverse = (originalEntryId: string) => {
    if (inFlightRef.current) return;
    inFlightRef.current = true;
    setFeedback(null);
    startTransition(async () => {
      try {
        const res = await reverseJournalEntryAction({
          originalEntryId,
          reason: reverseReason,
          idempotencyKey: crypto.randomUUID(),
        });
        if (res.ok) {
          setReverseTargetId(null);
          setFeedback({
            type: "success",
            message:
              res.data.status === "AWAITING_APPROVAL"
                ? `Reversal command ${res.data.commandId} staged as AWAITING_APPROVAL (4-eyes Maker-Checker gate). Approve as Checker in Governance & COB.`
                : `Posted linked mirror reversal ${res.data.reversalEntryId ?? res.data.commandId} for ${res.data.originalEntryId}.`,
          });
          reloadWorkbench(state.assetCode);
        } else {
          setReverseTargetId(null);
          setFeedback({
            type: "error",
            code: res.code,
            message: res.message,
          });
        }
      } catch (err: unknown) {
        setReverseTargetId(null);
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

  return (
    <div className="min-h-screen bg-[#f8f9fa]">
      {/* Odoo 19 Control Panel */}
      <ControlPanel
        breadcrumbs={[
          { label: "Home", href: "/" },
          { label: "Accounting & GL" },
          {
            label:
              activeTab === "OVERVIEW"
                ? "Overview"
                : activeTab === "COA"
                  ? "Chart of Accounts"
                  : activeTab === "POSTER"
                    ? "Post Journal"
                    : "Journal Register",
          },
        ]}
        searchValue={coaSearch}
        onSearchChange={activeTab === "COA" ? setCoaSearch : undefined}
        searchPlaceholder="Search code or name..."
        primaryActionLabel={
          activeTab === "POSTER" ? "Back to Overview" : "Post Journal"
        }
        onPrimaryAction={() =>
          setActiveTab(activeTab === "POSTER" ? "OVERVIEW" : "POSTER")
        }
        rightSlot={
          <div className="flex flex-wrap items-center gap-2 shrink-0">
            <div className="flex h-[34px] items-center gap-1.5 rounded-md border border-[#dee2e6] bg-white px-2.5 text-xs">
              <label htmlFor="coa-asset-select" className="text-[#334155]">
                Asset
              </label>
              <select
                id="coa-asset-select"
                aria-label="Rollup Asset"
                value={state.assetCode}
                disabled={isPending}
                onChange={(e) => handleAssetChange(e.target.value as AssetCode)}
                className="cursor-pointer bg-transparent font-mono font-semibold text-[#0f172a] outline-none"
              >
                <option value="USD">USD</option>
                <option value="GOLD_G">GOLD_G</option>
                <option value="SPEC_UNIT">SPEC_UNIT</option>
              </select>
              <AssetUnitBadge assetCode={state.assetCode} />
            </div>

            {state.totalAccounts < 70 && (
              <button
                type="button"
                onClick={handleSeedCoa}
                disabled={isPending}
                className="inline-flex h-[34px] items-center gap-1.5 rounded-md border border-[#ced4da] bg-white px-3 text-xs font-semibold text-[#0f4c3a] transition-colors hover:bg-[#e6f0ec] disabled:opacity-50 whitespace-nowrap shrink-0"
              >
                <Database className="h-3.5 w-3.5" aria-hidden="true" />
                Seed 70-Account COA
              </button>
            )}
          </div>
        }
      />

      <div className="mx-auto max-w-[1600px] space-y-4 px-4 py-4">
        {/* Action Feedback Banner */}
        {feedback && (
          <div
            role={feedback.type === "error" ? "alert" : "status"}
            className={`flex items-start justify-between gap-3 rounded-lg border px-4 py-3 text-xs ${
              feedback.type === "success"
                ? "border-[#0f4c3a]/25 bg-[#e6f0ec] text-[#0f4c3a]"
                : "border-rose-200 bg-rose-50/70 text-rose-900"
            }`}
          >
            <div className="flex items-start gap-2.5">
              {feedback.type === "success" ? (
                <CheckCircle2
                  className="mt-0.5 h-4 w-4 shrink-0 text-[#0f4c3a]"
                  aria-hidden="true"
                />
              ) : (
                <AlertTriangle
                  className="mt-0.5 h-4 w-4 shrink-0 text-rose-700"
                  aria-hidden="true"
                />
              )}
              <div>
                {feedback.code && (
                  <span className="mr-1.5 font-mono font-semibold">
                    [{feedback.code}]
                  </span>
                )}
                <span>{feedback.message}</span>
              </div>
            </div>
            <button
              type="button"
              onClick={() => setFeedback(null)}
              aria-label="Dismiss notification"
              className="text-[#334155] hover:text-[#0f172a]"
            >
              <X className="h-3.5 w-3.5" aria-hidden="true" />
            </button>
          </div>
        )}

        {/* Compact Tabbed Navigation (mobile/tablet only; desktop uses Odoo 19 top bar) */}
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[#dee2e6] lg:hidden">
          <div
            role="tablist"
            aria-label="Ledger Workbench Tabs"
            className="flex w-full flex-wrap items-center gap-1 sm:w-auto"
          >
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "OVERVIEW"}
              onClick={() => setActiveTab("OVERVIEW")}
              className={`inline-flex items-center gap-1.5 border-b-2 px-3 py-2 text-xs font-semibold transition-colors whitespace-nowrap ${
                activeTab === "OVERVIEW"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              <LayoutDashboard className="h-3.5 w-3.5" aria-hidden="true" />
              Overview
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "COA"}
              onClick={() => setActiveTab("COA")}
              className={`border-b-2 px-3 py-2 text-xs font-semibold transition-colors whitespace-nowrap ${
                activeTab === "COA"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              Hierarchical COA ({state.totalAccounts})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "POSTER"}
              onClick={() => setActiveTab("POSTER")}
              className={`border-b-2 px-3 py-2 text-xs font-semibold transition-colors whitespace-nowrap ${
                activeTab === "POSTER"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              Journal &amp; Rules Poster
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === "REGISTER"}
              onClick={() => setActiveTab("REGISTER")}
              className={`border-b-2 px-3 py-2 text-xs font-semibold transition-colors whitespace-nowrap ${
                activeTab === "REGISTER"
                  ? "border-[#0f4c3a] text-[#0f4c3a]"
                  : "border-transparent text-[#334155] hover:border-[#ced4da] hover:text-[#0f172a]"
              }`}
            >
              Journal Register ({state.journals.length})
            </button>
          </div>
        </div>

        {/* OVERVIEW LANDING TAB */}
        {activeTab === "OVERVIEW" && (
          <div className="space-y-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Chart of Accounts
                </div>
                <div className="mt-1.5 font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {state.totalAccounts} Accounts
                </div>
                <div className="mt-1 font-mono text-[11px] text-[#5b646c]">
                  {state.headerCount} Header / {state.detailCount} Detail
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Posted Journals
                </div>
                <div className="mt-1.5 font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                  {state.journals.length}
                </div>
                <div className="mt-1 text-[11px] text-[#5b646c]">
                  {state.journals.filter((j) => j.status === "REVERSED").length} reversed · Append-only ledger
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Active Rollup Asset
                </div>
                <div className="mt-1.5 flex items-center gap-2">
                  <span className="font-mono text-xl font-bold text-[#0f4c3a]">
                    {state.assetCode}
                  </span>
                  <AssetUnitBadge assetCode={state.assetCode} />
                </div>
                <div className="mt-1 font-mono text-[11px] text-[#5b646c]">
                  Business Date {state.businessDate}
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white px-4 py-3.5">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-[#495057]">
                  Double-Entry Rules
                </div>
                <div className="mt-1.5 flex items-center gap-2">
                  <span className="font-mono text-xl font-bold text-[#0f172a] mizan-tabular">
                    {state.rules.filter((r) => !r.disabled).length} Active
                  </span>
                  <StatusBadge status="BALANCED" label="ENFORCED" />
                </div>
                <div className="mt-1 text-[11px] text-[#5b646c]">
                  {state.rules.length} total posting rule(s) in {state.officeId}
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-7">
                <div className="flex items-center justify-between border-b border-[#e9ecef] pb-3">
                  <div>
                    <h2 className="text-sm font-bold text-[#0f172a]">COA Root Class Rollup ({state.assetCode})</h2>
                    <p className="text-xs text-[#5b646c]">Top-level balance tree across asset, liability, equity &amp; income classes</p>
                  </div>
                  <button
                    type="button"
                    onClick={() => setActiveTab("COA")}
                    className="text-xs font-semibold text-[#0f4c3a] hover:underline"
                  >
                    Expand tree →
                  </button>
                </div>
                <div className="mt-3 overflow-x-auto">
                  <table className="w-full text-left text-xs">
                    <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                      <tr>
                        <th className="px-3 py-2">Code</th>
                        <th className="px-3 py-2">Class Name</th>
                        <th className="px-3 py-2">Type</th>
                        <th className="px-3 py-2 text-right">Rolled-Up Balance</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#f1f3f5]">
                      {state.tree.map((node) => (
                        <tr key={node.glCode} className="hover:bg-[#f8f9fa]">
                          <td className="px-3 py-2 font-mono font-bold text-[#0f4c3a]">{node.glCode}</td>
                          <td className="px-3 py-2 font-medium text-[#212529]">{node.name}</td>
                          <td className="px-3 py-2 font-mono text-[10.5px] text-[#5b646c]">{node.classification}</td>
                          <td className="px-3 py-2 text-right font-mono font-semibold text-[#0f172a] mizan-tabular">
                            {formatMinor(BigInt(node.rolledUpBalanceMinor || "0"), state.assetCode)}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>

              <div className="rounded-lg border border-[#dee2e6] bg-white p-5 lg:col-span-5">
                <div className="border-b border-[#e9ecef] pb-3">
                  <h2 className="text-sm font-bold text-[#0f172a]">Quick Actions</h2>
                  <p className="text-xs text-[#5b646c]">Navigate directly into COA management or manual posting</p>
                </div>
                <div className="mt-3 space-y-2">
                  {[
                    {
                      tab: "COA" as WorkbenchTab,
                      title: "Chart of Accounts Tree",
                      desc: `Browse, expand & edit ${state.totalAccounts} GL accounts`,
                      icon: BookOpen,
                    },
                    {
                      tab: "POSTER" as WorkbenchTab,
                      title: "Post Manual Journal",
                      desc: "Balanced multi-leg journal entry with rules engine",
                      icon: FilePlus2,
                    },
                    {
                      tab: "REGISTER" as WorkbenchTab,
                      title: "Journal Register",
                      desc: `Inspect or reverse ${state.journals.length} posted entry(ies)`,
                      icon: RotateCcw,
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
                <h2 className="text-sm font-bold text-[#0f172a]">Recent Journal Entries</h2>
                <button
                  type="button"
                  onClick={() => setActiveTab("REGISTER")}
                  className="text-xs font-semibold text-[#0f4c3a] hover:underline"
                >
                  View all entries →
                </button>
              </div>
              {state.journals.length === 0 ? (
                <div className="px-5 py-6 text-center text-xs text-[#5b646c]">No journal entries posted yet.</div>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full text-left text-xs">
                    <thead className="border-b border-[#e9ecef] bg-[#f8f9fa] text-[10.5px] font-semibold uppercase text-[#5b646c]">
                      <tr>
                        <th className="px-4 py-2">Entry ID</th>
                        <th className="px-4 py-2">Date</th>
                        <th className="px-4 py-2">Module</th>
                        <th className="px-4 py-2">Description</th>
                        <th className="px-4 py-2">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#f1f3f5]">
                      {state.journals.slice(0, 5).map((je) => (
                        <tr
                          key={je.entryId}
                          onClick={() => {
                            setExpandedJournalId(je.entryId);
                            setActiveTab("REGISTER");
                          }}
                          className="cursor-pointer hover:bg-[#e6f4f1]/40"
                        >
                          <td className="px-4 py-2 font-mono font-bold text-[#0f4c3a]">{je.entryId}</td>
                          <td className="px-4 py-2 font-mono text-[#5b646c]">{je.effectiveDate}</td>
                          <td className="px-4 py-2 font-mono text-[10.5px] text-[#495057]">{je.sourceModule}</td>
                          <td className="px-4 py-2 text-[#212529]">
                            <div className="max-w-[340px] truncate">{je.description}</div>
                          </td>
                          <td className="px-4 py-2"><StatusBadge status={je.status} /></td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          </div>
        )}

        {/* ================================================================= */}
        {/* TAB 1: HIERARCHICAL CHART OF ACCOUNTS TREE                        */}
        {/* ================================================================= */}
        {activeTab === "COA" && (
          <section
            role="tabpanel"
            aria-label="Hierarchical Chart of Accounts"
            className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white"
          >
            {/* Desktop + Mobile COA Action Toolbar (search lives in ControlPanel above) */}
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#e9ecef] bg-[#f8f9fa] px-4 py-2.5">
              <span className="text-xs font-medium text-[#495057]">
                Showing {flattenedCoa.length} of {state.totalAccounts} accounts ({state.assetCode})
              </span>
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  onClick={() =>
                    setExpandedCodes(new Set(collectHeaderCodes(state.tree)))
                  }
                  className="rounded-md border border-[#dee2e6] bg-white px-2.5 py-1.5 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9]"
                >
                  Expand All
                </button>
                <button
                  type="button"
                  onClick={() => setExpandedCodes(new Set())}
                  className="rounded-md border border-[#dee2e6] bg-white px-2.5 py-1.5 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9]"
                >
                  Collapse
                </button>
                <button
                  type="button"
                  onClick={openCreateAccountModal}
                  className="inline-flex items-center gap-1.5 rounded-md border border-[#0f4c3a]/30 bg-white px-3 py-1.5 text-xs font-semibold text-[#0f4c3a] hover:bg-[#e6f0ec]"
                >
                  <Plus className="h-3.5 w-3.5" aria-hidden="true" />
                  New Account
                </button>
              </div>
            </div>
            {state.tree.length === 0 ? (
              <div className="px-6 py-12 text-center">
                <p className="text-sm font-semibold text-[#0f172a]">
                  Chart of Accounts Not Yet Seeded
                </p>
                <p className="mt-1 text-xs text-[#334155]">
                  Initialize the locked 70-account Islamic banking COA (17
                  HEADER, 53 DETAIL across 6 classifications) for epoch{" "}
                  <span className="font-mono">{state.epochId}</span>.
                </p>
                <button
                  type="button"
                  onClick={handleSeedCoa}
                  disabled={isPending}
                  className="mt-4 inline-flex items-center gap-1.5 rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-semibold text-white hover:bg-[#0a3629] disabled:opacity-50"
                >
                  <Database className="h-3.5 w-3.5" aria-hidden="true" />
                  Seed 70-Account COA
                </button>
              </div>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full border-collapse text-left text-xs">
                  <thead className="sticky top-0 z-10 bg-[#f8f9fa]">
                    <tr className="h-[40px] border-b border-[#dee2e6] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                      <th className="px-4">GL Code &amp; Name</th>
                      <th className="px-3">Usage / Side</th>
                      <th className="px-3">Posting</th>
                      <th className="px-3">Assets</th>
                      <th className="px-4 text-right">
                        Own ({state.assetCode})
                      </th>
                      <th className="px-4 text-right">
                        Rolled-Up ({state.assetCode})
                      </th>
                      <th className="px-3 text-right">Edit</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#dee2e6]">
                    {flattenedCoa.map(({ node, depth }) => {
                      const isHeader = node.usage === "HEADER";
                      const isExpanded = expandedCodes.has(node.glCode);
                      const isContraAsset =
                        node.classification === "ASSET" &&
                        node.normalSide === "CREDIT";
                      const fullAccount = state.accounts.find(
                        (a) => a.glCode === node.glCode
                      );

                      return (
                        <tr
                          key={node.glCode}
                          className={`h-[40px] transition-colors hover:bg-[#f1f5f9] ${
                            isHeader ? "bg-[#f8f9fa]/70 font-medium" : ""
                          } ${node.disabled ? "opacity-55" : ""}`}
                        >
                          <td className="px-4 py-1.5">
                            <div
                              className="flex items-center gap-1.5"
                              style={{ paddingLeft: `${depth * 18}px` }}
                            >
                              {isHeader ? (
                                <button
                                  type="button"
                                  onClick={() => toggleExpand(node.glCode)}
                                  aria-label={
                                    isExpanded
                                      ? `Collapse ${node.glCode}`
                                      : `Expand ${node.glCode}`
                                  }
                                  className="flex h-5 w-5 items-center justify-center rounded text-[#334155] hover:bg-[#e7ebed]"
                                >
                                  {isExpanded ? (
                                    <ChevronDown className="h-3.5 w-3.5" />
                                  ) : (
                                    <ChevronRight className="h-3.5 w-3.5" />
                                  )}
                                </button>
                              ) : (
                                <span className="inline-block w-5 shrink-0" />
                              )}
                              <span className="font-mono font-semibold text-[#0f172a] mizan-tabular">
                                {node.glCode}
                              </span>
                              <span
                                className={
                                  isHeader
                                    ? "font-semibold text-[#0f172a]"
                                    : "text-[#334155]"
                                }
                              >
                                {node.name}
                              </span>
                              {isContraAsset && (
                                <span className="font-mono text-[11px] font-medium text-[#8a5a00]">
                                  (Contra)
                                </span>
                              )}
                              {node.tagCode && (
                                <span className="font-mono text-[11px] text-[#0a5c56]">
                                  · {node.tagCode}
                                </span>
                              )}
                            </div>
                          </td>
                          <td className="px-3 py-1.5 font-mono text-[11px] text-[#334155] whitespace-nowrap">
                            {node.usage} · {node.normalSide}
                          </td>
                          <td className="px-3 py-1.5 text-[#334155] whitespace-nowrap">
                            {node.disabled ? (
                              <StatusBadge status="CLOSED" label="Disabled" />
                            ) : isHeader ? (
                              "Rollup Only"
                            ) : node.manualEntriesAllowed ? (
                              "Manual Allowed"
                            ) : (
                              "Control Only"
                            )}
                          </td>
                          <td className="px-3 py-1.5 whitespace-nowrap">
                            <div className="inline-flex flex-wrap items-center gap-1">
                              {node.allowedAssets.map((a) => (
                                <AssetUnitBadge key={a} assetCode={a} />
                              ))}
                            </div>
                          </td>
                          <td className="px-4 py-1.5 text-right font-mono text-[#334155] mizan-tabular whitespace-nowrap">
                            {isHeader
                              ? "—"
                              : formatMinor(
                                  BigInt(node.ownBalanceMinor),
                                  state.assetCode
                                )}
                          </td>
                          <td
                            className={`px-4 py-1.5 text-right font-mono mizan-tabular whitespace-nowrap ${
                              isHeader
                                ? "font-semibold text-[#0f172a]"
                                : "text-[#0f172a]"
                            }`}
                          >
                            {formatMinor(
                              BigInt(node.rolledUpBalanceMinor),
                              state.assetCode
                            )}
                          </td>
                          <td className="px-3 py-1.5 text-right">
                            {fullAccount && (
                              <button
                                type="button"
                                onClick={() => openEditAccountModal(fullAccount)}
                                aria-label={`Edit GL account ${node.glCode}`}
                                className="inline-flex h-7 w-7 items-center justify-center rounded text-[#334155] hover:bg-[#e7ebed] hover:text-[#0f172a]"
                              >
                                <Pencil className="h-3.5 w-3.5" aria-hidden="true" />
                              </button>
                            )}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            )}
          </section>
        )}

      {/* ================================================================= */}
      {/* TAB 2: MANUAL JOURNAL & ACCOUNTING RULE POSTER                    */}
      {/* ================================================================= */}
      {activeTab === "POSTER" && (
        <section
          role="tabpanel"
          aria-label="Journal and Accounting Rule Poster"
          className="grid grid-cols-1 gap-5 lg:grid-cols-3"
        >
          {/* Left 2 cols: Multi-Leg Journal Poster */}
          <form
            onSubmit={handlePostJournal}
            className="o_form_sheet space-y-5 lg:col-span-2"
          >
            <div className="flex flex-wrap items-start justify-between gap-3 border-b border-[#dee2e6] pb-4">
              <div>
                <h2 className="text-sm font-semibold text-[#0f172a]">
                  Post Multi-Leg Journal Entry
                </h2>
                <p className="mt-0.5 text-xs text-[#334155]">
                  Supports arbitrary N &ge; 2 legs across USD, GOLD_G, and
                  SPEC_UNIT with per-asset zero-sum validation.
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  onClick={loadTwoLegPreset}
                  className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-2.5 py-1 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9]"
                >
                  2-Leg Preset (1140/3220)
                </button>
                <button
                  type="button"
                  onClick={loadSevenLegPreset}
                  className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-2.5 py-1 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9]"
                >
                  7-Leg Balanced Preset
                </button>
              </div>
            </div>

            {/* Metadata Row */}
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
              <div className="sm:col-span-1">
                <label
                  htmlFor="journal-effective-date"
                  className="block text-xs font-medium text-[#334155]"
                >
                  Effective Date
                </label>
                <input
                  id="journal-effective-date"
                  type="date"
                  value={effectiveDate}
                  onChange={(e) => setEffectiveDate(e.target.value)}
                  required
                  className="mt-1 h-9 w-full rounded-md border border-[#ced4da] bg-white px-2.5 font-mono text-xs text-[#0f172a] outline-none focus:border-[#0f4c3a]"
                />
              </div>

              <div className="sm:col-span-2">
                <label
                  htmlFor="journal-rule-select"
                  className="block text-xs font-medium text-[#334155]"
                >
                  Accounting Rule Template (Optional)
                </label>
                <select
                  id="journal-rule-select"
                  value={selectedRuleId}
                  onChange={(e) => handleApplyRuleSelection(e.target.value)}
                  className="mt-1 h-9 w-full rounded-md border border-[#ced4da] bg-white px-2.5 text-xs text-[#0f172a] outline-none focus:border-[#0f4c3a]"
                >
                  <option value="">None — Unrestricted Manual Posting</option>
                  {state.rules
                    .filter((r) => !r.disabled)
                    .map((r) => (
                      <option key={r.ruleId} value={r.ruleId}>
                        {r.name} ({r.ruleId})
                      </option>
                    ))}
                </select>
              </div>
            </div>

            {ruleHint && (
              <div className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-3 py-2 font-mono text-[11px] text-[#334155]">
                {ruleHint}
              </div>
            )}

            <div>
              <label
                htmlFor="journal-description"
                className="block text-xs font-medium text-[#334155]"
              >
                Journal Description
              </label>
              <input
                id="journal-description"
                type="text"
                value={journalDesc}
                onChange={(e) => setJournalDesc(e.target.value)}
                required
                placeholder="Describe business rationale for this entry"
                className="mt-1 h-9 w-full rounded-md border border-[#ced4da] bg-white px-3 text-xs text-[#0f172a] outline-none focus:border-[#0f4c3a]"
              />
            </div>

            {/* Dynamic Legs Table */}
            <div className="space-y-2">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-[#334155]">
                  Journal Legs ({draftLegs.length})
                </span>
                <button
                  type="button"
                  onClick={addDraftLeg}
                  className="inline-flex items-center gap-1 rounded-md border border-[#dee2e6] bg-white px-2.5 py-1 text-xs font-medium text-[#334155] hover:bg-[#f1f5f9]"
                >
                  <Plus className="h-3.5 w-3.5" aria-hidden="true" />
                  Add Leg
                </button>
              </div>

              <div className="overflow-x-auto rounded-md border border-[#dee2e6]">
                <table className="w-full border-collapse text-left text-xs">
                  <thead className="sticky top-0 z-10 bg-[#f8f9fa]">
                    <tr className="h-[40px] border-b border-[#dee2e6] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                      <th className="px-2">#</th>
                      <th className="px-2">GL Account</th>
                      <th className="px-1.5">Asset</th>
                      <th className="px-1.5">Side</th>
                      <th className="px-1.5 text-right">Amount</th>
                      <th className="px-1.5">Memo</th>
                      <th className="px-1.5" />
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#dee2e6]">
                    {draftLegs.map((leg, idx) => (
                      <tr key={leg.id} className="h-[40px] hover:bg-[#f1f5f9]">
                        <td className="px-2 py-1 font-mono text-[#334155] mizan-tabular">
                          {idx + 1}
                        </td>
                        <td className="px-2 py-1">
                          <select
                            aria-label={`Leg ${idx + 1} GL Account`}
                            value={leg.glCode}
                            onChange={(e) =>
                              updateDraftLeg(leg.id, { glCode: e.target.value })
                            }
                            className="h-8 w-full min-w-[155px] max-w-[205px] rounded border border-[#ced4da] bg-white px-1.5 font-mono text-xs text-[#0f172a]"
                          >
                            {(manualDetailAccounts.length > 0
                              ? manualDetailAccounts
                              : allActiveDetailAccounts
                            ).map((acc) => (
                              <option key={acc.glCode} value={acc.glCode}>
                                {acc.glCode} — {acc.name}
                              </option>
                            ))}
                            {!manualDetailAccounts.some(
                              (a) => a.glCode === leg.glCode
                            ) &&
                              !allActiveDetailAccounts.some(
                                (a) => a.glCode === leg.glCode
                              ) && (
                                <option value={leg.glCode}>{leg.glCode}</option>
                              )}
                          </select>
                        </td>
                        <td className="px-1.5 py-1">
                          <select
                            aria-label={`Leg ${idx + 1} Asset`}
                            value={leg.assetCode}
                            onChange={(e) =>
                              updateDraftLeg(leg.id, {
                                assetCode: e.target.value as AssetCode,
                              })
                            }
                            className="h-8 w-[84px] rounded border border-[#ced4da] bg-white px-1 font-mono text-xs text-[#0f172a]"
                          >
                            <option value="USD">USD</option>
                            <option value="GOLD_G">GOLD_G</option>
                            <option value="SPEC_UNIT">SPEC_UNIT</option>
                          </select>
                        </td>
                        <td className="px-1.5 py-1">
                          <select
                            aria-label={`Leg ${idx + 1} Side`}
                            value={leg.side}
                            onChange={(e) =>
                              updateDraftLeg(leg.id, {
                                side: e.target.value as JournalSide,
                              })
                            }
                            className="h-8 w-[78px] rounded border border-[#ced4da] bg-white px-1 font-mono text-xs font-medium text-[#0f172a]"
                          >
                            <option value="DEBIT">DEBIT</option>
                            <option value="CREDIT">CREDIT</option>
                          </select>
                        </td>
                        <td className="px-1.5 py-1 text-right">
                          <input
                            aria-label={`Leg ${idx + 1} Amount`}
                            type="text"
                            inputMode="decimal"
                            value={leg.amountDecimal}
                            onChange={(e) =>
                              updateDraftLeg(leg.id, {
                                amountDecimal: e.target.value,
                              })
                            }
                            className="h-8 w-24 rounded border border-[#ced4da] bg-white px-2 text-right font-mono text-xs text-[#0f172a] mizan-tabular"
                          />
                        </td>
                        <td className="px-1.5 py-1">
                          <input
                            aria-label={`Leg ${idx + 1} Memo`}
                            type="text"
                            value={leg.memo}
                            onChange={(e) =>
                              updateDraftLeg(leg.id, { memo: e.target.value })
                            }
                            placeholder="Optional"
                            className="h-8 w-full min-w-[96px] rounded border border-[#ced4da] bg-white px-2 text-xs text-[#334155]"
                          />
                        </td>
                        <td className="px-1.5 py-1 text-right">
                          <button
                            type="button"
                            onClick={() => removeDraftLeg(leg.id)}
                            disabled={draftLegs.length <= 2}
                            aria-label={`Remove leg ${idx + 1}`}
                            className="inline-flex h-7 w-7 items-center justify-center rounded text-[#64748b] hover:bg-[#e7ebed] hover:text-rose-600 disabled:opacity-30"
                          >
                            <Trash2 className="h-3.5 w-3.5" aria-hidden="true" />
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>

            {/* Live Per-Asset Zero-Sum Balance Strip */}
            <div className="flex flex-col justify-between gap-3 rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-4 py-3 sm:flex-row sm:items-center">
              <div className="space-y-1 text-xs">
                {draftBalanceSummary.parseError ? (
                  <p className="font-medium text-rose-700">
                    {draftBalanceSummary.parseError}
                  </p>
                ) : (
                  draftBalanceSummary.perAsset.map((row) => (
                    <div
                      key={row.asset}
                      className="flex flex-wrap items-center gap-2.5 font-mono mizan-tabular"
                    >
                      <AssetUnitBadge assetCode={row.asset} />
                      <span className="text-[#334155]">
                        DR {formatMinor(row.debit, row.asset)}
                      </span>
                      <span className="text-[#334155]">
                        CR {formatMinor(row.credit, row.asset)}
                      </span>
                      <StatusBadge
                        status={row.balanced ? "BALANCED" : "VARIANCE"}
                        label={row.balanced ? "Balanced" : "Out of Balance"}
                      />
                    </div>
                  ))
                )}
              </div>

              <button
                type="submit"
                disabled={isPending || !draftBalanceSummary.allBalanced}
                className="inline-flex items-center justify-center gap-1.5 rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-semibold text-white transition-colors hover:bg-[#0a3629] disabled:cursor-not-allowed disabled:opacity-50 whitespace-nowrap shrink-0"
              >
                <FilePlus2 className="h-3.5 w-3.5" aria-hidden="true" />
                Post Journal Entry
              </button>
            </div>
          </form>

          {/* Right 1 col: Accounting Rules Manager */}
          <div className="o_form_sheet space-y-5">
            <div>
              <h2 className="text-sm font-semibold text-[#0f172a]">
                Accounting Rules
              </h2>
              <p className="mt-0.5 text-xs text-[#334155]">
                Constrain manual postings to fixed GL accounts or account tags.
              </p>
            </div>

            {state.rules.length === 0 ? (
              <p className="rounded-md border border-[#dee2e6] bg-[#f8f9fa] px-3 py-4 text-xs text-[#334155]">
                No accounting rules configured for this epoch yet.
              </p>
            ) : (
              <ul className="divide-y divide-[#dee2e6] text-xs">
                {state.rules.map((rule) => (
                  <li
                    key={rule.ruleId}
                    className="flex items-start justify-between gap-2 py-2.5"
                  >
                    <div className="min-w-0">
                      <div className="font-medium text-[#0f172a]">
                        {rule.name}
                      </div>
                      <div className="mt-0.5 font-mono text-[11px] text-[#334155]">
                        {rule.ruleId} · DR{" "}
                        {rule.debitGlCode ?? `tag:${rule.debitTagCode}`} / CR{" "}
                        {rule.creditGlCode ?? `tag:${rule.creditTagCode}`}
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() =>
                        handleToggleRule(rule.ruleId, !rule.disabled)
                      }
                      className="rounded border border-[#dee2e6] px-2 py-1 text-[11px] font-medium text-[#334155] hover:bg-[#f1f5f9] shrink-0"
                    >
                      {rule.disabled ? "Enable" : "Disable"}
                    </button>
                  </li>
                ))}
              </ul>
            )}

            <form
              onSubmit={handleCreateRule}
              className="space-y-3 border-t border-[#dee2e6] pt-4 text-xs"
            >
              <h3 className="font-semibold text-[#0f172a]">
                Create Accounting Rule
              </h3>
              <div>
                <label
                  htmlFor="rule-name"
                  className="block text-[#334155]"
                >
                  Rule Name
                </label>
                <input
                  id="rule-name"
                  type="text"
                  required
                  value={ruleForm.name}
                  onChange={(e) =>
                    setRuleForm((f) => ({ ...f, name: e.target.value }))
                  }
                  placeholder="e.g. Capital Injection Rule"
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2.5 text-xs text-[#0f172a]"
                />
              </div>
              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label htmlFor="rule-dr-gl" className="block text-[#334155]">
                    Debit GL Code
                  </label>
                  <input
                    id="rule-dr-gl"
                    type="text"
                    value={ruleForm.debitGlCode}
                    onChange={(e) =>
                      setRuleForm((f) => ({ ...f, debitGlCode: e.target.value }))
                    }
                    placeholder="1140"
                    className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2 font-mono text-xs text-[#0f172a]"
                  />
                </div>
                <div>
                  <label htmlFor="rule-cr-gl" className="block text-[#334155]">
                    Credit GL Code
                  </label>
                  <input
                    id="rule-cr-gl"
                    type="text"
                    value={ruleForm.creditGlCode}
                    onChange={(e) =>
                      setRuleForm((f) => ({ ...f, creditGlCode: e.target.value }))
                    }
                    placeholder="3220"
                    className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2 font-mono text-xs text-[#0f172a]"
                  />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label htmlFor="rule-dr-tag" className="block text-[#334155]">
                    Or Debit Tag
                  </label>
                  <input
                    id="rule-dr-tag"
                    type="text"
                    value={ruleForm.debitTagCode}
                    onChange={(e) =>
                      setRuleForm((f) => ({
                        ...f,
                        debitTagCode: e.target.value,
                      }))
                    }
                    placeholder="OPTIONAL"
                    className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2 font-mono text-xs text-[#0f172a]"
                  />
                </div>
                <div>
                  <label htmlFor="rule-cr-tag" className="block text-[#334155]">
                    Or Credit Tag
                  </label>
                  <input
                    id="rule-cr-tag"
                    type="text"
                    value={ruleForm.creditTagCode}
                    onChange={(e) =>
                      setRuleForm((f) => ({
                        ...f,
                        creditTagCode: e.target.value,
                      }))
                    }
                    placeholder="OPTIONAL"
                    className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2 font-mono text-xs text-[#0f172a]"
                  />
                </div>
              </div>
              <button
                type="submit"
                disabled={isPending}
                className="w-full rounded-md bg-[#0f4c3a] px-3 py-2 text-xs font-semibold text-white hover:bg-[#0a3629] disabled:opacity-50"
              >
                Save Accounting Rule
              </button>
            </form>
          </div>
        </section>
      )}

      {/* ================================================================= */}
      {/* TAB 3: JOURNAL REGISTER + MIRROR REVERSAL                         */}
      {/* ================================================================= */}
      {activeTab === "REGISTER" && (
        <section
          role="tabpanel"
          aria-label="Journal Register"
          className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white"
        >
          {state.journals.length === 0 ? (
            <div className="px-6 py-12 text-center">
              <p className="text-sm font-semibold text-[#0f172a]">
                No Journal Entries Posted Yet
              </p>
              <p className="mt-1 text-xs text-[#334155]">
                Switch to the Journal &amp; Rules Poster tab to post a manual or
                multi-leg entry.
              </p>
              <button
                type="button"
                onClick={() => setActiveTab("POSTER")}
                className="mt-4 rounded-md bg-[#0f4c3a] px-4 py-2 text-xs font-semibold text-white hover:bg-[#0a3629]"
              >
                Open Journal Poster
              </button>
            </div>
          ) : (
            <div className="divide-y divide-[#dee2e6]">
              {state.journals.map((je) => {
                const isExpanded = expandedJournalId === je.entryId;
                const isReversalEntry = je.reversesTransactionId !== null;
                const assetEntries = Object.entries(je.assetTotals);

                return (
                  <div key={je.entryId} className="px-4 py-3.5 hover:bg-[#f1f5f9]/50">
                    <div className="flex flex-col justify-between gap-3 sm:flex-row sm:items-center">
                      <div className="min-w-0 space-y-1">
                        <div className="flex flex-wrap items-center gap-2 font-mono text-xs">
                          <button
                            type="button"
                            onClick={() =>
                              setExpandedJournalId(
                                isExpanded ? null : je.entryId
                              )
                            }
                            className="inline-flex items-center gap-1 font-semibold text-[#0f172a] hover:text-[#0a5c56]"
                          >
                            {isExpanded ? (
                              <ChevronDown className="h-3.5 w-3.5 text-[#0f4c3a]" />
                            ) : (
                              <ChevronRight className="h-3.5 w-3.5 text-[#64748b]" />
                            )}
                            {je.entryId}
                          </button>
                          <span className="text-[#94a3b8]">·</span>
                          <span className="text-[#334155] mizan-tabular">
                            {je.effectiveDate}
                          </span>
                          <span className="text-[#94a3b8]">·</span>
                          <span className="text-[#334155]">
                            {je.sourceModule}
                          </span>
                          <StatusBadge status={je.status} />
                        </div>

                        <p className="text-xs text-[#334155]">
                          {je.description}
                        </p>

                        <div className="flex flex-wrap items-center gap-2 font-mono text-[11px] text-[#334155] mizan-tabular">
                          <span>{je.legs.length} legs</span>
                          <span className="text-[#94a3b8]">·</span>
                          {assetEntries.map(([asset, totals]) => (
                            <span
                              key={asset}
                              className="inline-flex items-center gap-1"
                            >
                              <AssetUnitBadge assetCode={asset} />
                              <span className="font-semibold text-[#0f172a]">
                                {formatMinor(
                                  BigInt(totals.debitMinor),
                                  asset as AssetCode
                                )}
                              </span>
                            </span>
                          ))}
                          <span className="text-[#94a3b8]">·</span>
                          <span>by {je.postedByActorId}</span>
                          {je.reversesTransactionId && (
                            <>
                              <span className="text-[#94a3b8]">·</span>
                              <span className="text-[#5b646c]">
                                Reverses {je.reversesTransactionId}
                              </span>
                            </>
                          )}
                          {je.reversedByTransactionId && (
                            <>
                              <span className="text-[#94a3b8]">·</span>
                              <span className="text-[#5b646c]">
                                Reversed by {je.reversedByTransactionId}
                              </span>
                            </>
                          )}
                        </div>
                      </div>

                      <div className="flex items-center gap-2 shrink-0">
                        {!isReversalEntry &&
                          je.status !== "REVERSED" &&
                          !je.reversedByTransactionId && (
                          <button
                            type="button"
                            onClick={() => {
                              setReverseReason("Operational correction");
                              setReverseTargetId(je.entryId);
                            }}
                            disabled={isPending}
                            className="inline-flex items-center gap-1.5 rounded-md border border-[#dee2e6] bg-white px-3 py-1.5 text-xs font-medium text-[#334155] transition-colors hover:bg-[#f1f5f9] whitespace-nowrap"
                          >
                            <RotateCcw
                              className="h-3.5 w-3.5"
                              aria-hidden="true"
                            />
                            Mirror Reverse
                          </button>
                        )}
                      </div>
                    </div>

                    {/* Inline Reversal Confirmation */}
                    {reverseTargetId === je.entryId && (
                      <div className="mt-3 flex flex-col gap-2.5 rounded-md border border-amber-200 bg-amber-50/70 p-3 sm:flex-row sm:items-center">
                        <label
                          htmlFor={`rev-reason-${je.entryId}`}
                          className="text-xs font-medium text-amber-900 whitespace-nowrap"
                        >
                          Reversal Reason
                        </label>
                        <input
                          id={`rev-reason-${je.entryId}`}
                          type="text"
                          value={reverseReason}
                          onChange={(e) => setReverseReason(e.target.value)}
                          className="h-8 flex-1 rounded border border-amber-300 bg-white px-2.5 text-xs text-[#0f172a]"
                        />
                        <div className="flex items-center gap-2">
                          <button
                            type="button"
                            onClick={() =>
                              handleConfirmMirrorReverse(je.entryId)
                            }
                            disabled={isPending}
                            className="rounded-md bg-amber-700 px-3 py-1.5 text-xs font-medium text-white hover:bg-amber-800 disabled:opacity-50"
                          >
                            Confirm Reverse
                          </button>
                          <button
                            type="button"
                            onClick={() => setReverseTargetId(null)}
                            className="rounded-md border border-[#dee2e6] bg-white px-3 py-1.5 text-xs font-medium text-[#334155]"
                          >
                            Cancel
                          </button>
                        </div>
                      </div>
                    )}

                    {/* Expanded Leg Details */}
                    {isExpanded && (
                      <div className="mt-3 overflow-x-auto rounded-md border border-[#dee2e6] bg-[#f8f9fa]">
                        <table className="w-full border-collapse text-left text-xs">
                          <thead className="sticky top-0 z-10 bg-[#f8f9fa]">
                            <tr className="h-[40px] border-b border-[#dee2e6] text-[11px] font-semibold uppercase tracking-wider text-[#334155]">
                              <th className="px-3">#</th>
                              <th className="px-3">GL</th>
                              <th className="px-3">Asset</th>
                              <th className="px-3 text-right">Debit</th>
                              <th className="px-3 text-right">Credit</th>
                              <th className="px-3">Memo</th>
                            </tr>
                          </thead>
                          <tbody className="divide-y divide-[#dee2e6] font-mono mizan-tabular bg-white">
                            {je.legs.map((leg) => (
                              <tr
                                key={`${je.entryId}-${leg.lineNo}`}
                                className="h-[40px] hover:bg-[#f1f5f9]"
                              >
                                <td className="px-3 text-[#334155]">
                                  {leg.lineNo}
                                </td>
                                <td className="px-3 text-[#0f172a]">
                                  {leg.glCode}{" "}
                                  <span className="font-sans text-[#334155]">
                                    {leg.glName}
                                  </span>
                                </td>
                                <td className="px-3">
                                  <AssetUnitBadge assetCode={leg.assetCode} />
                                </td>
                                <td className="px-3 text-right text-[#0f172a]">
                                  {leg.side === "DEBIT"
                                    ? formatMinor(
                                        BigInt(leg.amountMinor),
                                        leg.assetCode
                                      )
                                    : "—"}
                                </td>
                                <td className="px-3 text-right text-[#0f172a]">
                                  {leg.side === "CREDIT"
                                    ? formatMinor(
                                        BigInt(leg.amountMinor),
                                        leg.assetCode
                                      )
                                    : "—"}
                                </td>
                                <td className="px-3 font-sans text-[#334155]">
                                  {leg.memo ?? "—"}
                                </td>
                              </tr>
                            ))}
                          </tbody>
                        </table>
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
          )}
        </section>
      )}

      {/* ================================================================= */}
      {/* CREATE / EDIT GL ACCOUNT MODAL                                    */}
      {/* ================================================================= */}
      {accountModalMode !== "CLOSED" && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label={
            accountModalMode === "CREATE"
              ? "Create GL Account"
              : `Edit GL Account ${accForm.glCode}`
          }
          className="fixed inset-0 z-50 flex items-center justify-center bg-[#0f172a]/35 p-4"
        >
          <form
            onSubmit={handleSubmitAccountModal}
            className="o_form_sheet w-full max-w-lg space-y-4 shadow-xl"
          >
            <div className="flex items-center justify-between border-b border-[#dee2e6] pb-3">
              <h2 className="text-sm font-semibold text-[#0f172a]">
                {accountModalMode === "CREATE"
                  ? "Create GL Account"
                  : `Edit GL Account ${accForm.glCode}`}
              </h2>
              <button
                type="button"
                onClick={() => setAccountModalMode("CLOSED")}
                aria-label="Close GL account modal"
                className="text-[#64748b] hover:text-[#0f172a]"
              >
                <X className="h-4 w-4" aria-hidden="true" />
              </button>
            </div>

            <div className="grid grid-cols-2 gap-3 text-xs">
              <div>
                <label htmlFor="acc-code" className="block text-[#334155]">
                  GL Code
                </label>
                <input
                  id="acc-code"
                  type="text"
                  required
                  disabled={accountModalMode === "EDIT"}
                  value={accForm.glCode}
                  onChange={(e) =>
                    setAccForm((f) => ({ ...f, glCode: e.target.value }))
                  }
                  placeholder="e.g. 1150"
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2 font-mono text-[#0f172a] disabled:bg-[#f1f5f9]"
                />
              </div>

              <div>
                <label htmlFor="acc-parent" className="block text-[#334155]">
                  Parent HEADER
                </label>
                <select
                  id="acc-parent"
                  value={accForm.parentId}
                  onChange={(e) =>
                    setAccForm((f) => ({ ...f, parentId: e.target.value }))
                  }
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] bg-white px-2 font-mono text-[#0f172a]"
                >
                  <option value="">None (Root HEADER)</option>
                  {headerAccounts
                    .filter((h) => h.glCode !== accForm.glCode)
                    .map((h) => (
                      <option key={h.glCode} value={h.glCode}>
                        {h.glCode} — {h.name}
                      </option>
                    ))}
                </select>
              </div>

              <div className="col-span-2">
                <label htmlFor="acc-name" className="block text-[#334155]">
                  Account Name
                </label>
                <input
                  id="acc-name"
                  type="text"
                  required
                  value={accForm.name}
                  onChange={(e) =>
                    setAccForm((f) => ({ ...f, name: e.target.value }))
                  }
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2.5 text-[#0f172a]"
                />
              </div>

              <div>
                <label
                  htmlFor="acc-classification"
                  className="block text-[#334155]"
                >
                  Classification
                </label>
                <select
                  id="acc-classification"
                  disabled={accountModalMode === "EDIT"}
                  value={accForm.classification}
                  onChange={(e) =>
                    setAccForm((f) => ({
                      ...f,
                      classification: e.target.value as GlClassification,
                    }))
                  }
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] bg-white px-2 text-[#0f172a] disabled:bg-[#f1f5f9]"
                >
                  {CLASSIFICATIONS.map((c) => (
                    <option key={c} value={c}>
                      {c}
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label htmlFor="acc-usage" className="block text-[#334155]">
                  Usage
                </label>
                <select
                  id="acc-usage"
                  value={accForm.usage}
                  onChange={(e) =>
                    setAccForm((f) => ({
                      ...f,
                      usage: e.target.value as GlUsage,
                    }))
                  }
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] bg-white px-2 text-[#0f172a]"
                >
                  <option value="DETAIL">DETAIL</option>
                  <option value="HEADER">HEADER</option>
                </select>
              </div>

              <div>
                <label htmlFor="acc-normal" className="block text-[#334155]">
                  Normal Side
                </label>
                <select
                  id="acc-normal"
                  disabled={accountModalMode === "EDIT"}
                  value={accForm.normalSide}
                  onChange={(e) =>
                    setAccForm((f) => ({
                      ...f,
                      normalSide: e.target.value as NormalSide,
                    }))
                  }
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] bg-white px-2 text-[#0f172a] disabled:bg-[#f1f5f9]"
                >
                  <option value="DEBIT">DEBIT</option>
                  <option value="CREDIT">CREDIT</option>
                </select>
              </div>

              <div>
                <label htmlFor="acc-assets" className="block text-[#334155]">
                  Allowed Assets (comma-sep)
                </label>
                <input
                  id="acc-assets"
                  type="text"
                  value={accForm.allowedAssetsText}
                  onChange={(e) =>
                    setAccForm((f) => ({
                      ...f,
                      allowedAssetsText: e.target.value,
                    }))
                  }
                  placeholder="USD,GOLD_G or *"
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2 font-mono text-[#0f172a]"
                />
              </div>

              <div className="col-span-2">
                <label htmlFor="acc-tag" className="block text-[#334155]">
                  Rule Tag Code (Optional)
                </label>
                <input
                  id="acc-tag"
                  type="text"
                  value={accForm.tagCode}
                  onChange={(e) =>
                    setAccForm((f) => ({ ...f, tagCode: e.target.value }))
                  }
                  placeholder="e.g. CASH_RAIL"
                  className="mt-1 h-8 w-full rounded border border-[#ced4da] px-2 font-mono text-[#0f172a]"
                />
              </div>

              <label className="flex items-center gap-2 text-[#334155]">
                <input
                  type="checkbox"
                  checked={
                    accForm.usage === "HEADER"
                      ? false
                      : accForm.manualEntriesAllowed
                  }
                  disabled={accForm.usage === "HEADER"}
                  onChange={(e) =>
                    setAccForm((f) => ({
                      ...f,
                      manualEntriesAllowed: e.target.checked,
                    }))
                  }
                />
                Allow Manual Entries
              </label>

              {accountModalMode === "EDIT" && (
                <label className="flex items-center gap-2 text-[#334155]">
                  <input
                    type="checkbox"
                    checked={accForm.disabled}
                    onChange={(e) =>
                      setAccForm((f) => ({ ...f, disabled: e.target.checked }))
                    }
                  />
                  Disable Account (Zero-Balance Guard)
                </label>
              )}
            </div>

            <div className="flex justify-end gap-2 border-t border-[#dee2e6] pt-3">
              <button
                type="button"
                onClick={() => setAccountModalMode("CLOSED")}
                className="rounded-md border border-[#dee2e6] bg-white px-3.5 py-1.5 text-xs font-medium text-[#334155]"
              >
                Cancel
              </button>
              <button
                type="submit"
                disabled={isPending}
                className="rounded-md bg-[#0f4c3a] px-4 py-1.5 text-xs font-semibold text-white hover:bg-[#0a3629] disabled:opacity-50"
              >
                {accountModalMode === "CREATE" ? "Create Account" : "Save Changes"}
              </button>
            </div>
          </form>
        </div>
      )}
      </div>
    </div>
  );
}
