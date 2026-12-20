"use server";

import { randomUUID } from "node:crypto";
import { revalidatePath } from "next/cache";
import { assertRole, getAllowedRolesForCommand } from "@/lib/auth";
import { getExecutionContext } from "@/lib/context";
import {
  serializeBankingError,
  type SerializedBankingError,
} from "@/lib/errors";
import { parseMinor, serializeBigInts } from "@/lib/money";
import { previewMurabahaOriginationTotal } from "@/modules/contracts/murabaha-origination";
import { lookupMurabahaTransactionAmountMinor } from "@/modules/contracts/murabaha-ibra-reversal";
import type {
  MurabahaContractDoc,
  MurabahaInstallmentDoc,
  MurabahaPaymentType,
  MurabahaTransactionDoc,
  OverduePolicyMode,
} from "@/modules/contracts/murabaha-types";
import { dispatchCommand } from "@/modules/governance/command-pipeline";
import type { SalamPaymentType } from "@/modules/contracts/salam-types";
import { loadContractsWorkbenchState } from "./loaders";

type ActionResult<T> = { ok: true; data: T } | SerializedBankingError;

export async function getContractsWorkbenchDataAction(): Promise<
  ActionResult<Awaited<ReturnType<typeof loadContractsWorkbenchState>>>
> {
  try {
    const ctx = await getExecutionContext();
    const state = await loadContractsWorkbenchState(ctx);
    return { ok: true, data: state };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function executeMurabahaContractAction(input: {
  partyId: string;
  lotId: string;
  qtyStr: string;
  marginStr: string;
  installmentCount: number;
  firstDueDate: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    contractId?: string;
    contract?: MurabahaContractDoc;
    installments?: MurabahaInstallmentDoc[];
    originationTx?: MurabahaTransactionDoc;
    costPriceMinor?: string;
    marginMinor?: string;
    totalSalePriceMinor?: string;
    journalEntryId?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:EXECUTE"),
      "MURABAHA_CONTRACT:EXECUTE"
    );
    const qtyMinor = parseMinor(input.qtyStr, "SPEC_UNIT");
    const marginMinor = parseMinor(input.marginStr, "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-exec-${input.partyId.trim()}-${randomUUID()}`;

    const preview = await previewMurabahaOriginationTotal(
      ctx,
      input.lotId,
      qtyMinor,
      marginMinor
    );
    const thresholdEvalMinor = preview
      ? preview.totalSalePriceMinor
      : marginMinor;

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:EXECUTE",
      {
        officeId: ctx.officeId,
        partyId: input.partyId.trim(),
        lotId: input.lotId.trim(),
        qtyMinor: qtyMinor.toString(10),
        marginMinor: marginMinor.toString(10),
        installmentCount: Number(input.installmentCount),
        firstDueDate: input.firstDueDate.trim(),
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: thresholdEvalMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/procurement");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          contractId?: string;
          contract?: MurabahaContractDoc;
          installments?: MurabahaInstallmentDoc[];
          originationTx?: MurabahaTransactionDoc;
          costPriceMinor?: string;
          marginMinor?: string;
          totalSalePriceMinor?: string;
          journalEntryId?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        contractId: res?.contractId,
        contract: res?.contract,
        installments: res?.installments,
        originationTx: res?.originationTx,
        costPriceMinor: res?.costPriceMinor,
        marginMinor: res?.marginMinor,
        totalSalePriceMinor: res?.totalSalePriceMinor,
        journalEntryId: res?.journalEntryId,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function repayMurabahaContractAction(input: {
  contractId: string;
  amountStr: string;
  paymentType: MurabahaPaymentType;
  sourceAccountId?: string;
  tellerSessionId?: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    txId?: string;
    journalEntryId?: string;
    allocatedPrincipalMinor?: string;
    allocatedMarginMinor?: string;
    allocatedTawidhMinor?: string;
    overpaymentSuspenseMinor?: string;
    contractStatus?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:REPAY"),
      "MURABAHA_CONTRACT:REPAY"
    );
    const amountMinor = parseMinor(input.amountStr, "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-repay-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:REPAY",
      {
        contractId: input.contractId.trim(),
        amountMinor: amountMinor.toString(10),
        paymentType: input.paymentType,
        sourceAccountId: input.sourceAccountId?.trim() || undefined,
        tellerSessionId: input.tellerSessionId?.trim() || undefined,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          txId?: string;
          journalEntryId?: string;
          allocatedPrincipalMinor?: string;
          allocatedMarginMinor?: string;
          allocatedTawidhMinor?: string;
          overpaymentSuspenseMinor?: string;
          contractStatus?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        txId: res?.txId,
        journalEntryId: res?.journalEntryId,
        allocatedPrincipalMinor: res?.allocatedPrincipalMinor,
        allocatedMarginMinor: res?.allocatedMarginMinor,
        allocatedTawidhMinor: res?.allocatedTawidhMinor,
        overpaymentSuspenseMinor: res?.overpaymentSuspenseMinor,
        contractStatus: res?.contractStatus,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function earlySettleMurabahaAction(input: {
  contractId: string;
  ibraRebateStr: string;
  paymentType: MurabahaPaymentType;
  sourceAccountId?: string;
  tellerSessionId?: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    txId?: string;
    journalEntryId?: string;
    netPayoffMinor?: string;
    ibraRebateMinor?: string;
    recognizedFinalMarginMinor?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:EARLY_SETTLE"),
      "MURABAHA_CONTRACT:EARLY_SETTLE"
    );
    const ibraRebateMinor = parseMinor(input.ibraRebateStr || "0.00", "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-ibra-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:EARLY_SETTLE",
      {
        contractId: input.contractId.trim(),
        ibraRebateMinor: ibraRebateMinor.toString(10),
        paymentType: input.paymentType,
        sourceAccountId: input.sourceAccountId?.trim() || undefined,
        tellerSessionId: input.tellerSessionId?.trim() || undefined,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: ibraRebateMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          txId?: string;
          journalEntryId?: string;
          netPayoffMinor?: string;
          ibraRebateMinor?: string;
          recognizedFinalMarginMinor?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        txId: res?.txId,
        journalEntryId: res?.journalEntryId,
        netPayoffMinor: res?.netPayoffMinor,
        ibraRebateMinor: res?.ibraRebateMinor,
        recognizedFinalMarginMinor: res?.recognizedFinalMarginMinor,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function reverseMurabahaTxAction(input: {
  contractId: string;
  targetTxId: string;
  reason: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    reversalTxId?: string;
    mirrorJournalEntryId?: string;
    contractStatus?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:REVERSE_TX"),
      "MURABAHA_CONTRACT:REVERSE_TX"
    );
    const targetTxId = input.targetTxId.trim();
    const idemKey =
      input.idempotencyKey?.trim() || `mrb-rev-${targetTxId}-${randomUUID()}`;
    const lookedUpAmt = await lookupMurabahaTransactionAmountMinor(
      ctx,
      targetTxId
    );

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:REVERSE_TX",
      {
        contractId: input.contractId.trim(),
        targetTxId,
        reason: input.reason.trim(),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: lookedUpAmt ?? 0n,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          reversalTxId?: string;
          mirrorJournalEntryId?: string;
          contractStatus?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        reversalTxId: res?.reversalTxId,
        mirrorJournalEntryId: res?.mirrorJournalEntryId,
        contractStatus: res?.contractStatus,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function accrueMurabahaMarginAction(input: {
  contractId: string;
  accrueNextUnaccrued?: boolean;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    accruedDeltaMinor?: string;
    installmentsAccrued?: number;
    journalEntryId?: string | null;
    txId?: string | null;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:ACCRUE_MARGIN"),
      "MURABAHA_CONTRACT:ACCRUE_MARGIN"
    );
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-accrue-${input.contractId.trim()}-${randomUUID()}`;
    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:ACCRUE_MARGIN",
      {
        contractId: input.contractId.trim(),
        accrueNextUnaccrued: Boolean(input.accrueNextUnaccrued),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
      }
    );

    revalidatePath("/apps/ledger");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          accruedDeltaMinor?: string;
          installmentsAccrued?: number;
          journalEntryId?: string | null;
          txId?: string | null;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        accruedDeltaMinor: res?.accruedDeltaMinor,
        installmentsAccrued: res?.installmentsAccrued,
        journalEntryId: res?.journalEntryId ?? null,
        txId: res?.txId ?? null,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function provisionMurabahaParAction(input: {
  contractId: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    daysPastDue?: number;
    parBucket?: string;
    rateBps?: number;
    targetAllowanceMinor?: string;
    previousAllowanceMinor?: string;
    deltaMinor?: string;
    journalEntryId?: string | null;
    overdueInstallmentsMarked?: number;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:PROVISION_PAR"),
      "MURABAHA_CONTRACT:PROVISION_PAR"
    );
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-par-${input.contractId.trim()}-${randomUUID()}`;
    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:PROVISION_PAR",
      {
        contractId: input.contractId.trim(),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
      }
    );

    revalidatePath("/apps/ledger");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          daysPastDue?: number;
          parBucket?: string;
          rateBps?: number;
          targetAllowanceMinor?: string;
          previousAllowanceMinor?: string;
          deltaMinor?: string;
          journalEntryId?: string | null;
          overdueInstallmentsMarked?: number;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        daysPastDue: res?.daysPastDue,
        parBucket: res?.parBucket,
        rateBps: res?.rateBps,
        targetAllowanceMinor: res?.targetAllowanceMinor,
        previousAllowanceMinor: res?.previousAllowanceMinor,
        deltaMinor: res?.deltaMinor,
        journalEntryId: res?.journalEntryId ?? null,
        overdueInstallmentsMarked: res?.overdueInstallmentsMarked,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function applyMurabahaOverdueAction(input: {
  contractId: string;
  policyMode: OverduePolicyMode;
  amountStr: string;
  paymentType: MurabahaPaymentType;
  sourceAccountId?: string;
  tellerSessionId?: string;
  solvencyVerified?: boolean;
  actualCostEvidenceRef?: string;
  verifiedDirectCostStr?: string;
  collectImmediately?: boolean;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    eventId?: string;
    txId?: string;
    journalEntryId?: string;
    policyMode?: OverduePolicyMode;
    amountMinor?: string;
    creditGlCode?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:APPLY_OVERDUE"),
      "MURABAHA_CONTRACT:APPLY_OVERDUE"
    );
    const amountMinor = parseMinor(input.amountStr, "USD");
    const verifiedDirectCostMinor =
      input.verifiedDirectCostStr && input.verifiedDirectCostStr.trim().length > 0
        ? parseMinor(input.verifiedDirectCostStr, "USD").toString(10)
        : undefined;
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-overdue-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:APPLY_OVERDUE",
      {
        contractId: input.contractId.trim(),
        policyMode: input.policyMode,
        amountMinor: amountMinor.toString(10),
        paymentType: input.paymentType,
        sourceAccountId: input.sourceAccountId?.trim() || undefined,
        tellerSessionId: input.tellerSessionId?.trim() || undefined,
        solvencyVerified: Boolean(input.solvencyVerified),
        actualCostEvidenceRef: input.actualCostEvidenceRef?.trim() || undefined,
        verifiedDirectCostMinor,
        collectImmediately: Boolean(input.collectImmediately),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          eventId?: string;
          txId?: string;
          journalEntryId?: string;
          policyMode?: OverduePolicyMode;
          amountMinor?: string;
          creditGlCode?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        eventId: res?.eventId,
        txId: res?.txId,
        journalEntryId: res?.journalEntryId,
        policyMode: res?.policyMode,
        amountMinor: res?.amountMinor,
        creditGlCode: res?.creditGlCode,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function rescheduleMurabahaAction(input: {
  contractId: string;
  newInstallmentCount: number;
  newFirstDueDate: string;
  reason: string;
  additionalMarginStr?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    supersededCount?: number;
    remainingPrincipalMinor?: string;
    remainingMarginMinor?: string;
    rescheduleCount?: number;
    txId?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:RESCHEDULE"),
      "MURABAHA_CONTRACT:RESCHEDULE"
    );
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-resched-${input.contractId.trim()}-${randomUUID()}`;
    const additionalMarginMinor =
      input.additionalMarginStr && input.additionalMarginStr.trim().length > 0
        ? parseMinor(input.additionalMarginStr, "USD").toString(10)
        : undefined;

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:RESCHEDULE",
      {
        contractId: input.contractId.trim(),
        newInstallmentCount: Number(input.newInstallmentCount),
        newFirstDueDate: input.newFirstDueDate.trim(),
        reason: input.reason.trim(),
        additionalMarginMinor,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
      }
    );

    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          supersededCount?: number;
          remainingPrincipalMinor?: string;
          remainingMarginMinor?: string;
          rescheduleCount?: number;
          txId?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        supersededCount: res?.supersededCount,
        remainingPrincipalMinor: res?.remainingPrincipalMinor,
        remainingMarginMinor: res?.remainingMarginMinor,
        rescheduleCount: res?.rescheduleCount,
        txId: res?.txId,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function writeOffMurabahaAction(input: {
  contractId: string;
  reason: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    writtenOffPrincipalMinor?: string;
    writtenOffMarginMinor?: string;
    allowanceUsedMinor?: string;
    shortfallExpenseMinor?: string;
    journalEntryId?: string;
    txId?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:WRITE_OFF"),
      "MURABAHA_CONTRACT:WRITE_OFF"
    );
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-wo-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:WRITE_OFF",
      {
        contractId: input.contractId.trim(),
        reason: input.reason.trim(),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
      }
    );

    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          writtenOffPrincipalMinor?: string;
          writtenOffMarginMinor?: string;
          allowanceUsedMinor?: string;
          shortfallExpenseMinor?: string;
          journalEntryId?: string;
          txId?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        writtenOffPrincipalMinor: res?.writtenOffPrincipalMinor,
        writtenOffMarginMinor: res?.writtenOffMarginMinor,
        allowanceUsedMinor: res?.allowanceUsedMinor,
        shortfallExpenseMinor: res?.shortfallExpenseMinor,
        journalEntryId: res?.journalEntryId,
        txId: res?.txId,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function recoverWriteOffMurabahaAction(input: {
  contractId: string;
  recoveryAmountStr: string;
  paymentType: MurabahaPaymentType;
  sourceAccountId?: string;
  tellerSessionId?: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    recoveryAmountMinor?: string;
    totalRecoveredPrincipalMinor?: string;
    contractStatus?: string;
    journalEntryId?: string;
    txId?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("MURABAHA_CONTRACT:RECOVER_WRITEOFF"),
      "MURABAHA_CONTRACT:RECOVER_WRITEOFF"
    );
    const recoveryAmountMinor = parseMinor(input.recoveryAmountStr, "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `mrb-rec-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "MURABAHA_CONTRACT:RECOVER_WRITEOFF",
      {
        contractId: input.contractId.trim(),
        recoveryAmountMinor: recoveryAmountMinor.toString(10),
        paymentType: input.paymentType,
        sourceAccountId: input.sourceAccountId?.trim() || undefined,
        tellerSessionId: input.tellerSessionId?.trim() || undefined,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: recoveryAmountMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          recoveryAmountMinor?: string;
          totalRecoveredPrincipalMinor?: string;
          contractStatus?: string;
          journalEntryId?: string;
          txId?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        recoveryAmountMinor: res?.recoveryAmountMinor,
        totalRecoveredPrincipalMinor: res?.totalRecoveredPrincipalMinor,
        contractStatus: res?.contractStatus,
        journalEntryId: res?.journalEntryId,
        txId: res?.txId,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function executeSalamAdvanceAction(input: {
  sellerPartyId: string;
  sku: string;
  itemName: string;
  commodityGradeSpec: string;
  warehouseId: string;
  totalAdvanceStr: string;
  contractedQtyStr: string;
  maturityDate: string;
  paymentType: SalamPaymentType;
  sellerDepositAccountId?: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    contractId?: string;
    journalEntryId?: string;
    totalAdvanceMinor?: string;
    contractedQtyMinor?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("SALAM_CONTRACT:EXECUTE_ADVANCE"),
      "SALAM_CONTRACT:EXECUTE_ADVANCE"
    );
    const totalAdvanceMinor = parseMinor(input.totalAdvanceStr, "USD");
    const contractedQtyMinor = parseMinor(input.contractedQtyStr, "SPEC_UNIT");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `salam-adv-${input.sellerPartyId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "SALAM_CONTRACT:EXECUTE_ADVANCE",
      {
        sellerPartyId: input.sellerPartyId.trim(),
        sku: input.sku.trim(),
        itemName: input.itemName.trim(),
        commodityGradeSpec: input.commodityGradeSpec.trim(),
        warehouseId: input.warehouseId.trim(),
        totalAdvanceMinor: totalAdvanceMinor.toString(10),
        contractedQtyMinor: contractedQtyMinor.toString(10),
        maturityDate: input.maturityDate.trim(),
        paymentType: input.paymentType,
        sellerDepositAccountId:
          input.sellerDepositAccountId?.trim() || undefined,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: totalAdvanceMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/procurement");
    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          contractId?: string;
          journalEntryId?: string;
          totalAdvanceMinor?: string;
          contractedQtyMinor?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        contractId: res?.contractId,
        journalEntryId: res?.journalEntryId,
        totalAdvanceMinor: res?.totalAdvanceMinor,
        contractedQtyMinor: res?.contractedQtyMinor,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function fulfillSalamDeliveryAction(input: {
  contractId: string;
  deliveredQtyStr: string;
  qualityInspectionRef: string;
  batchId?: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    deliveryId?: string;
    lotId?: string;
    journalEntryId?: string;
    deliveryMode?: string;
    deliveredQtyMinor?: string;
    costTransferMinor?: string;
    remainingQtyAfterMinor?: string;
    remainingAdvanceAfterMinor?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("SALAM_CONTRACT:FULFILL_DELIVERY"),
      "SALAM_CONTRACT:FULFILL_DELIVERY"
    );
    const deliveredQtyMinor = parseMinor(input.deliveredQtyStr, "SPEC_UNIT");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `salam-del-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "SALAM_CONTRACT:FULFILL_DELIVERY",
      {
        contractId: input.contractId.trim(),
        deliveredQtyMinor: deliveredQtyMinor.toString(10),
        qualityInspectionRef: input.qualityInspectionRef.trim(),
        batchId: input.batchId?.trim() || undefined,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: deliveredQtyMinor,
        assetCode: "SPEC_UNIT",
      }
    );

    revalidatePath("/apps/procurement");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          deliveryId?: string;
          lotId?: string;
          journalEntryId?: string;
          deliveryMode?: string;
          deliveredQtyMinor?: string;
          costTransferMinor?: string;
          remainingQtyAfterMinor?: string;
          remainingAdvanceAfterMinor?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        deliveryId: res?.deliveryId,
        lotId: res?.lotId,
        journalEntryId: res?.journalEntryId,
        deliveryMode: res?.deliveryMode,
        deliveredQtyMinor: res?.deliveredQtyMinor,
        costTransferMinor: res?.costTransferMinor,
        remainingQtyAfterMinor: res?.remainingQtyAfterMinor,
        remainingAdvanceAfterMinor: res?.remainingAdvanceAfterMinor,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function spotSellSalamInventoryAction(input: {
  lotId: string;
  buyerPartyId: string;
  soldQtyStr: string;
  saleProceedsStr: string;
  paymentType: SalamPaymentType;
  buyerDepositAccountId?: string;
  note?: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    saleId?: string;
    journalEntryId?: string;
    soldQtyMinor?: string;
    carryingCostMinor?: string;
    saleProceedsMinor?: string;
    outcome?: "GAIN" | "BREAKEVEN" | "LOSS";
    realizedGainMinor?: string;
    realizedLossMinor?: string;
    legsCount?: number;
    pnlGlCode?: string | null;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("SALAM_INVENTORY:SPOT_SALE"),
      "SALAM_INVENTORY:SPOT_SALE"
    );
    const soldQtyMinor = parseMinor(input.soldQtyStr, "SPEC_UNIT");
    const saleProceedsMinor = parseMinor(input.saleProceedsStr, "USD");
    const idemKey =
      input.idempotencyKey?.trim() ||
      `salam-spot-${input.lotId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "SALAM_INVENTORY:SPOT_SALE",
      {
        lotId: input.lotId.trim(),
        buyerPartyId: input.buyerPartyId.trim(),
        soldQtyMinor: soldQtyMinor.toString(10),
        saleProceedsMinor: saleProceedsMinor.toString(10),
        paymentType: input.paymentType,
        buyerDepositAccountId:
          input.buyerDepositAccountId?.trim() || undefined,
        note: input.note?.trim() || undefined,
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
        amountMinor: saleProceedsMinor,
        assetCode: "USD",
      }
    );

    revalidatePath("/apps/procurement");
    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          saleId?: string;
          journalEntryId?: string;
          soldQtyMinor?: string;
          carryingCostMinor?: string;
          saleProceedsMinor?: string;
          outcome?: "GAIN" | "BREAKEVEN" | "LOSS";
          realizedGainMinor?: string;
          realizedLossMinor?: string;
          legsCount?: number;
          pnlGlCode?: string | null;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        saleId: res?.saleId,
        journalEntryId: res?.journalEntryId,
        soldQtyMinor: res?.soldQtyMinor,
        carryingCostMinor: res?.carryingCostMinor,
        saleProceedsMinor: res?.saleProceedsMinor,
        outcome: res?.outcome,
        realizedGainMinor: res?.realizedGainMinor,
        realizedLossMinor: res?.realizedLossMinor,
        legsCount: res?.legsCount,
        pnlGlCode: res?.pnlGlCode ?? null,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function extendSalamMaturityAction(input: {
  contractId: string;
  newMaturityDate: string;
  reason: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    contractId?: string;
    previousMaturityDate?: string;
    newMaturityDate?: string;
    extensionCount?: number;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("SALAM_CONTRACT:EXTEND_MATURITY"),
      "SALAM_CONTRACT:EXTEND_MATURITY"
    );
    const idemKey =
      input.idempotencyKey?.trim() ||
      `salam-ext-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "SALAM_CONTRACT:EXTEND_MATURITY",
      {
        contractId: input.contractId.trim(),
        newMaturityDate: input.newMaturityDate.trim(),
        reason: input.reason.trim(),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
      }
    );

    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          contractId?: string;
          previousMaturityDate?: string;
          newMaturityDate?: string;
          extensionCount?: number;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        contractId: res?.contractId,
        previousMaturityDate: res?.previousMaturityDate,
        newMaturityDate: res?.newMaturityDate,
        extensionCount: res?.extensionCount,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function declareSalamDefaultAction(input: {
  contractId: string;
  reason: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    contractId?: string;
    defaultMarkedDate?: string;
    defaultReason?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("SALAM_CONTRACT:DECLARE_DEFAULT"),
      "SALAM_CONTRACT:DECLARE_DEFAULT"
    );
    const idemKey =
      input.idempotencyKey?.trim() ||
      `salam-def-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "SALAM_CONTRACT:DECLARE_DEFAULT",
      {
        contractId: input.contractId.trim(),
        reason: input.reason.trim(),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
      }
    );

    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          contractId?: string;
          defaultMarkedDate?: string;
          defaultReason?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        contractId: res?.contractId,
        defaultMarkedDate: res?.defaultMarkedDate,
        defaultReason: res?.defaultReason,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function cancelSalamRefundAction(input: {
  contractId: string;
  refundPaymentType: SalamPaymentType;
  sellerDepositAccountId?: string;
  reason: string;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: string;
    contractId?: string;
    journalEntryId?: string;
    refundedAdvanceMinor?: string;
    cancelledQtyMinor?: string;
    fundSourceGlCode?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("SALAM_CONTRACT:CANCEL_REFUND"),
      "SALAM_CONTRACT:CANCEL_REFUND"
    );
    const idemKey =
      input.idempotencyKey?.trim() ||
      `salam-cancel-${input.contractId.trim()}-${randomUUID()}`;

    const dispatched = await dispatchCommand(
      ctx,
      "SALAM_CONTRACT:CANCEL_REFUND",
      {
        contractId: input.contractId.trim(),
        refundPaymentType: input.refundPaymentType,
        sellerDepositAccountId:
          input.sellerDepositAccountId?.trim() || undefined,
        reason: input.reason.trim(),
        idempotencyKey: idemKey,
      },
      {
        idempotencyKey: idemKey,
      }
    );

    revalidatePath("/apps/deposits");
    revalidatePath("/apps/ledger");
    revalidatePath("/apps/parties");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    const res = dispatched.result as
      | {
          contractId?: string;
          journalEntryId?: string;
          refundedAdvanceMinor?: string;
          cancelledQtyMinor?: string;
          fundSourceGlCode?: string;
        }
      | undefined;

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        contractId: res?.contractId,
        journalEntryId: res?.journalEntryId,
        refundedAdvanceMinor: res?.refundedAdvanceMinor,
        cancelledQtyMinor: res?.cancelledQtyMinor,
        fundSourceGlCode: res?.fundSourceGlCode,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export type ContractsWorkbenchActionState = Awaited<
  ReturnType<typeof loadContractsWorkbenchState>
>;
