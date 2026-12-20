import "server-only";

import type { ExecutionContext } from "@/lib/context";
import { BankingError } from "@/lib/errors";
import { epochColFromCtx, getFirebaseAdmin } from "@/lib/firebase-admin";
import { serializeBigInts } from "@/lib/money";
import { loadProductGlMappingTx } from "@/modules/accounting/product-gl.service";
import type { GlBalanceDoc } from "@/modules/ledger/types";
import { listParties } from "@/modules/parties/party-service";
import { listInventoryLots } from "@/modules/procurement/inventory-service";
import {
  listGoodsReceiptNotes,
  listPurchaseOrders,
  listSupplierSettlements,
} from "@/modules/procurement/procurement-service";

export interface ProcurementControlBalances {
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

export async function loadProcurementControlBalances(
  ctx: ExecutionContext
): Promise<ProcurementControlBalances> {
  const { db } = getFirebaseAdmin();
  let inventoryGlCode = "1410";
  let gitGlCode = "1430";
  let payableGlCode = "2210";
  let wireGlCode = "1140";
  let vaultGlCode = "1110";

  // R2-06: Fetch PROC-STD mapping and office gl_balances in parallel to eliminate sequential RTT
  const [procMapping, officeBalancesSnap] = await Promise.all([
    loadProductGlMappingTx(null, ctx, "PROC-STD", db).catch((err: unknown) => {
      // R4-12: Only fall back when PROC-STD is genuinely not seeded (404 / PRODUCT_MAPPING_NOT_FOUND)
      if (
        err instanceof BankingError &&
        (err.code === "PRODUCT_MAPPING_NOT_FOUND" || err.httpStatus === 404)
      ) {
        return null;
      }
      throw err;
    }),
    epochColFromCtx(db, ctx, "gl_balances")
      .where("officeId", "==", ctx.officeId)
      .get(),
  ]);

  if (procMapping) {
    inventoryGlCode = procMapping.roleBindings.INVENTORY_ASSET ?? inventoryGlCode;
    gitGlCode = procMapping.roleBindings.GOODS_IN_TRANSIT ?? gitGlCode;
    payableGlCode = procMapping.roleBindings.SUPPLIER_PAYABLE ?? payableGlCode;
    vaultGlCode = procMapping.roleBindings.FUND_SOURCE ?? vaultGlCode;
    wireGlCode = procMapping.paymentTypeOverrides.WIRE ?? wireGlCode;
  }

  const usdBalancesByGl = new Map<string, string>();
  for (const docSnap of officeBalancesSnap.docs) {
    const doc = docSnap.data() as GlBalanceDoc;
    if (doc.assetCode === "USD") {
      usdBalancesByGl.set(doc.glCode, doc.netBalanceMinor ?? "0");
    }
  }

  const readBal = (glCode: string): string =>
    usdBalancesByGl.get(glCode) ?? "0";

  return {
    inventoryGlCode,
    inventoryBalanceMinor: readBal(inventoryGlCode),
    gitGlCode,
    gitBalanceMinor: readBal(gitGlCode),
    payableGlCode,
    payableBalanceMinor: readBal(payableGlCode),
    wireGlCode,
    wireBalanceMinor: readBal(wireGlCode),
    vaultGlCode,
    vaultBalanceMinor: readBal(vaultGlCode),
  };
}

export async function loadProcurementWorkbenchState(ctx: ExecutionContext) {
  const [purchaseOrders, grns, settlements, lots, parties, controlBalances] =
    await Promise.all([
      listPurchaseOrders(ctx),
      listGoodsReceiptNotes(ctx),
      listSupplierSettlements(ctx),
      listInventoryLots(ctx),
      listParties(ctx),
      loadProcurementControlBalances(ctx),
    ]);

  const verifiedSuppliers = parties
    .filter(
      (p) =>
        p.partyType === "SUPPLIER" &&
        p.kycStatus === "ACTIVE" &&
        p.supplierProfile?.verificationStatus === "VERIFIED"
    )
    .map((s) => ({
      partyId: s.partyId,
      legalName: s.legalName,
      officeId: s.officeId,
      tradeLicenseRef: s.supplierProfile?.tradeLicenseRef ?? "",
      categories: s.supplierProfile?.allowedCommodityCategories ?? [],
    }));

  return serializeBigInts({
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    officeId: ctx.officeId,
    actorId: ctx.actorId,
    role: ctx.role,
    businessDate: ctx.businessDate,
    dayStatus: ctx.dayStatus,
    purchaseOrders,
    grns,
    settlements,
    lots,
    verifiedSuppliers,
    controlBalances,
  });
}
