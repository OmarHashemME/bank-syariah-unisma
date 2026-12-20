"use server";

import { randomUUID } from "node:crypto";
import { revalidatePath } from "next/cache";
import { assertRole, getAllowedRolesForCommand } from "@/lib/auth";
import { getExecutionContext } from "@/lib/context";
import {
  serializeBankingError,
  type SerializedBankingError,
} from "@/lib/errors";
import {
  mulDivRoundHalfUp,
  parseMinor,
  serializeBigInts,
} from "@/lib/money";
import { dispatchCommand } from "@/modules/governance/command-pipeline";
import type {
  ApprovePurchaseOrderInput,
  CancelPurchaseOrderInput,
  CreatePurchaseOrderInput,
  GoodsReceiptNoteDoc,
  InventoryLotDoc,
  PurchaseOrderDoc,
  ReceiveGoodsInput,
  SettleSupplierInput,
  SupplierSettlementChannel,
  SupplierSettlementDoc,
} from "@/modules/procurement/types";
import {
  loadProcurementWorkbenchState,
  type ProcurementControlBalances,
} from "./loaders";

export type { ProcurementControlBalances };

type ActionResult<T> = { ok: true; data: T } | SerializedBankingError;

export async function getProcurementWorkbenchDataAction(): Promise<
  ActionResult<Record<string, unknown>>
> {
  try {
    const ctx = await getExecutionContext();
    const state = await loadProcurementWorkbenchState(ctx);
    return { ok: true, data: state as Record<string, unknown> };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function createPurchaseOrderAction(input: {
  poId?: string;
  supplierPartyId: string;
  sku: string;
  batchId: string;
  itemName: string;
  warehouseId: string;
  orderedQtyUnits: string;
  unitCostUsd: string;
  orderedTotalCostUsd?: string;
  submitForApproval?: boolean;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    idempotentReplay: boolean;
    po?: PurchaseOrderDoc;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("PROCUREMENT_PO:CREATE"),
      "PROCUREMENT_PO:CREATE"
    );
    const orderedQtyMinor = parseMinor(input.orderedQtyUnits, "SPEC_UNIT");
    const unitCostMinor = parseMinor(input.unitCostUsd, "USD");
    const totalCostMinor =
      input.orderedTotalCostUsd && input.orderedTotalCostUsd.trim().length > 0
        ? parseMinor(input.orderedTotalCostUsd, "USD")
        : mulDivRoundHalfUp(orderedQtyMinor, unitCostMinor, 1000n);

    const payload: CreatePurchaseOrderInput = {
      poId: input.poId?.trim() || undefined,
      supplierPartyId: input.supplierPartyId.trim(),
      sku: input.sku.trim().toUpperCase(),
      batchId: input.batchId.trim().toUpperCase(),
      itemName: input.itemName.trim(),
      warehouseId: input.warehouseId.trim().toUpperCase(),
      orderedQtyMinor: orderedQtyMinor.toString(),
      unitCostMinor: unitCostMinor.toString(),
      orderedTotalCostMinor: totalCostMinor.toString(),
      submitForApproval: input.submitForApproval ?? true,
    };

    const key =
      input.idempotencyKey?.trim() ||
      `PO-CREATE-${payload.poId ?? payload.sku}-${randomUUID().slice(0, 8)}`;

    const dispatched = await dispatchCommand<
      CreatePurchaseOrderInput,
      PurchaseOrderDoc
    >(ctx, "PROCUREMENT_PO:CREATE", payload, { idempotencyKey: key });

    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        idempotentReplay: dispatched.idempotentReplay,
        po: dispatched.result,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function approvePurchaseOrderAction(input: {
  poId: string;
  decision: "SUBMIT" | "APPROVE" | "REJECT";
  reason?: string;
  expectedVersion?: number;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    idempotentReplay: boolean;
    po?: PurchaseOrderDoc;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("PROCUREMENT_PO:APPROVE"),
      "PROCUREMENT_PO:APPROVE"
    );
    const payload: ApprovePurchaseOrderInput = {
      poId: input.poId.trim().toUpperCase(),
      decision: input.decision,
      reason: input.reason?.trim() || undefined,
      expectedVersion: input.expectedVersion,
    };

    const key =
      input.idempotencyKey?.trim() ||
      `PO-${payload.decision}-${payload.poId}-${randomUUID().slice(0, 8)}`;

    const dispatched = await dispatchCommand<
      ApprovePurchaseOrderInput,
      PurchaseOrderDoc
    >(ctx, "PROCUREMENT_PO:APPROVE", payload, {
      idempotencyKey: key,
      expectedVersion: payload.expectedVersion,
    });

    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        idempotentReplay: dispatched.idempotentReplay,
        po: dispatched.result,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function cancelPurchaseOrderAction(input: {
  poId: string;
  reason: string;
  expectedVersion?: number;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    idempotentReplay: boolean;
    po?: PurchaseOrderDoc;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("PROCUREMENT_PO:CANCEL"),
      "PROCUREMENT_PO:CANCEL"
    );
    const payload: CancelPurchaseOrderInput = {
      poId: input.poId.trim().toUpperCase(),
      reason: input.reason.trim(),
      expectedVersion: input.expectedVersion,
    };

    const key =
      input.idempotencyKey?.trim() ||
      `PO-CANCEL-${payload.poId}-${randomUUID().slice(0, 8)}`;

    const dispatched = await dispatchCommand<
      CancelPurchaseOrderInput,
      PurchaseOrderDoc
    >(ctx, "PROCUREMENT_PO:CANCEL", payload, {
      idempotencyKey: key,
      expectedVersion: payload.expectedVersion,
    });

    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        idempotentReplay: dispatched.idempotentReplay,
        po: dispatched.result,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function receiveGoodsAction(input: {
  grnId?: string;
  poId: string;
  acceptedQtyUnits: string;
  rejectedQtyUnits: string;
  rejectionReason?: string;
  expectedPoVersion?: number;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    idempotentReplay: boolean;
    po?: PurchaseOrderDoc;
    grn?: GoodsReceiptNoteDoc;
    lot?: InventoryLotDoc | null;
    journalId?: string | null;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("PROCUREMENT_PO:RECEIVE_GOODS"),
      "PROCUREMENT_PO:RECEIVE_GOODS"
    );
    const acceptedQtyMinor = parseMinor(
      input.acceptedQtyUnits.trim() || "0",
      "SPEC_UNIT"
    );
    const rejectedQtyMinor = parseMinor(
      input.rejectedQtyUnits.trim() || "0",
      "SPEC_UNIT"
    );

    const payload: ReceiveGoodsInput = {
      grnId: input.grnId?.trim() || undefined,
      poId: input.poId.trim().toUpperCase(),
      acceptedQtyMinor: acceptedQtyMinor.toString(),
      rejectedQtyMinor: rejectedQtyMinor.toString(),
      rejectionReason: input.rejectionReason?.trim() || undefined,
      expectedPoVersion: input.expectedPoVersion,
    };

    const key =
      input.idempotencyKey?.trim() ||
      `GRN-${payload.poId}-${randomUUID().slice(0, 8)}`;

    const dispatched = await dispatchCommand<
      ReceiveGoodsInput,
      {
        po: PurchaseOrderDoc;
        grn: GoodsReceiptNoteDoc;
        lot: InventoryLotDoc | null;
        journalId: string | null;
      }
    >(ctx, "PROCUREMENT_PO:RECEIVE_GOODS", payload, {
      idempotencyKey: key,
      expectedVersion: payload.expectedPoVersion,
    });

    revalidatePath("/apps/ledger");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        idempotentReplay: dispatched.idempotentReplay,
        po: dispatched.result?.po,
        grn: dispatched.result?.grn,
        lot: dispatched.result?.lot,
        journalId: dispatched.result?.journalId,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}

export async function settleSupplierAction(input: {
  settlementId?: string;
  poId: string;
  amountUsd: string;
  paymentType: SupplierSettlementChannel;
  expectedPoVersion?: number;
  idempotencyKey?: string;
}): Promise<
  ActionResult<{
    commandId: string;
    status: "PROCESSED" | "AWAITING_APPROVAL";
    idempotentReplay: boolean;
    po?: PurchaseOrderDoc;
    settlement?: SupplierSettlementDoc;
    journalId?: string;
  }>
> {
  try {
    const ctx = await getExecutionContext();
    assertRole(
      ctx,
      getAllowedRolesForCommand("PROCUREMENT_PO:SETTLE_SUPPLIER"),
      "PROCUREMENT_PO:SETTLE_SUPPLIER"
    );
    const amountMinor = parseMinor(input.amountUsd, "USD");

    const payload: SettleSupplierInput = {
      settlementId: input.settlementId?.trim() || undefined,
      poId: input.poId.trim().toUpperCase(),
      amountMinor: amountMinor.toString(),
      paymentType: input.paymentType,
      expectedPoVersion: input.expectedPoVersion,
    };

    const key =
      input.idempotencyKey?.trim() ||
      `SET-${payload.poId}-${randomUUID().slice(0, 8)}`;

    const dispatched = await dispatchCommand<
      SettleSupplierInput,
      {
        po: PurchaseOrderDoc;
        settlement: SupplierSettlementDoc;
        journalId: string;
      }
    >(ctx, "PROCUREMENT_PO:SETTLE_SUPPLIER", payload, {
      idempotencyKey: key,
      amountMinor,
      expectedVersion: payload.expectedPoVersion,
    });

    revalidatePath("/apps/ledger");
    revalidatePath("/apps/governance");
    revalidatePath("/", "layout");

    return {
      ok: true,
      data: serializeBigInts({
        commandId: dispatched.commandId,
        status: dispatched.status,
        idempotentReplay: dispatched.idempotentReplay,
        po: dispatched.result?.po,
        settlement: dispatched.result?.settlement,
        journalId: dispatched.result?.journalId,
      }),
    };
  } catch (err: unknown) {
    return serializeBankingError(err);
  }
}
