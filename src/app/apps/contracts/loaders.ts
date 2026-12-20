import "server-only";

import type { ExecutionContext } from "@/lib/context";
import {
  epochColFromCtx,
  epochDocFromCtx,
  getFirebaseAdmin,
} from "@/lib/firebase-admin";
import { serializeBigInts } from "@/lib/money";
import type { GlBalanceDoc } from "@/modules/ledger/types";
import type { ProductGlMappingDoc } from "@/modules/products/types";
import {
  listMurabahaContracts,
  listMurabahaInstallments,
  listMurabahaTransactions,
} from "@/modules/contracts/murabaha-origination";
import { listMurabahaOverdueEvents } from "@/modules/contracts/murabaha-lifecycle-ops";
import { addMonthsClamped } from "@/modules/contracts/murabaha-schedule";
import type { MurabahaOverdueEventDoc } from "@/modules/contracts/murabaha-types";
import { listDepositAccounts } from "@/modules/deposits/deposit-service";
import { listTellerSessions } from "@/modules/deposits/teller-service";
import { listParties } from "@/modules/parties/party-service";
import { listInventoryLots } from "@/modules/procurement/inventory-service";
import {
  listSalamContracts,
  listSalamDeliveries,
} from "@/modules/contracts/salam-core";
import {
  listSalamSpotSales,
  type SalamSpotSaleRecord,
} from "@/modules/contracts/salam-lifecycle-ops";
import type {
  SalamContractDoc,
  SalamDeliveryDoc,
} from "@/modules/contracts/salam-types";

export async function loadContractsWorkbenchState(ctx: ExecutionContext) {
  const { db } = getFirebaseAdmin();
  const mrbProductRef = epochDocFromCtx(
    db,
    ctx,
    "product_gl_mappings",
    "MRB-RETAIL-01"
  );
  const slmProductRef = epochDocFromCtx(
    db,
    ctx,
    "product_gl_mappings",
    "SLM-AGRI-01"
  );

  const partialLoadErrors: string[] = [];
  const capture =
    <T,>(label: string, fallback: T) =>
    (err: unknown): T => {
      const msg = err instanceof Error ? err.message : String(err);
      partialLoadErrors.push(`${label}: ${msg}`);
      return fallback;
    };

  const [
    contracts,
    installments,
    transactions,
    allInventoryLots,
    parties,
    allDepositAccounts,
    allTellerSessions,
    overdueEvents,
    salamContracts,
    salamDeliveries,
    salamSpotSales,
    productSnaps,
    officeBalancesSnap,
  ] = await Promise.all([
    listMurabahaContracts(ctx),
    listMurabahaInstallments(ctx),
    listMurabahaTransactions(ctx),
    listInventoryLots(ctx),
    listParties(ctx),
    listDepositAccounts(ctx).catch(capture("deposit_accounts", [])),
    listTellerSessions(ctx).catch(capture("teller_sessions", [])),
    listMurabahaOverdueEvents(ctx).catch(
      capture("murabaha_overdue_events", [] as MurabahaOverdueEventDoc[])
    ),
    listSalamContracts(ctx).catch(
      capture("salam_contracts", [] as SalamContractDoc[])
    ),
    listSalamDeliveries(ctx).catch(
      capture("salam_deliveries", [] as SalamDeliveryDoc[])
    ),
    listSalamSpotSales(ctx).catch(
      capture("salam_spot_sales", [] as SalamSpotSaleRecord[])
    ),
    db
      .getAll(mrbProductRef, slmProductRef)
      .catch(capture("product_gl_mappings", [null, null] as const)),
    epochColFromCtx(db, ctx, "gl_balances")
      .where("officeId", "==", ctx.officeId)
      .get()
      .catch(capture("gl_balances", null)),
  ]);

  const mrbProduct =
    productSnaps[0] && productSnaps[0].exists
      ? (productSnaps[0].data() as ProductGlMappingDoc)
      : null;
  const slmProduct =
    productSnaps[1] && productSnaps[1].exists
      ? (productSnaps[1].data() as ProductGlMappingDoc)
      : null;

  const balMap = new Map<string, bigint>();
  if (officeBalancesSnap) {
    for (const d of officeBalancesSnap.docs) {
      const b = d.data() as GlBalanceDoc;
      balMap.set(`${b.glCode}__${b.assetCode}`, BigInt(b.netBalanceMinor));
    }
  }

  const readBal = (glCode: string, asset: "USD" | "SPEC_UNIT" = "USD"): bigint =>
    glCode ? (balMap.get(`${glCode}__${asset}`) ?? 0n) : 0n;

  const mrbRoles = mrbProduct?.roleBindings ?? {};
  const slmRoles = slmProduct?.roleBindings ?? {};

  const inventoryGlCode = mrbRoles.INVENTORY_ASSET ?? "";
  const receivableControlGlCode = mrbRoles.RECEIVABLE_CONTROL ?? "";
  const deferredMarginRecvGlCode = mrbRoles.DEFERRED_MARGIN_RECV ?? "";
  const unearnedMarginGlCode = mrbRoles.UNEARNED_MARGIN ?? "";
  const recognizedMarginGlCode = mrbRoles.RECOGNIZED_MARGIN_INCOME ?? "";
  const lossAllowanceGlCode = mrbRoles.LOSS_ALLOWANCE ?? "";
  const charityTazirGlCode = mrbRoles.CHARITY_TAZIR_POOL ?? "";
  const overpaymentSuspenseGlCode = mrbRoles.OVERPAYMENT_SUSPENSE ?? "";

  const controlBalances = {
    inventoryGlCode,
    inventoryMinor: readBal(inventoryGlCode),
    receivableControlGlCode,
    receivableControlMinor: readBal(receivableControlGlCode),
    deferredMarginRecvGlCode,
    deferredMarginRecvMinor: readBal(deferredMarginRecvGlCode),
    unearnedMarginGlCode,
    unearnedMarginMinor: readBal(unearnedMarginGlCode),
    recognizedMarginGlCode,
    recognizedMarginMinor: readBal(recognizedMarginGlCode),
    lossAllowanceGlCode,
    lossAllowanceMinor: readBal(lossAllowanceGlCode),
    charityTazirGlCode,
    charityTazirMinor: readBal(charityTazirGlCode),
  };

  const provisionExpenseGlCode = mrbRoles.PROVISION_EXPENSE ?? "";
  const writeOffExpenseGlCode = mrbRoles.WRITE_OFF_EXPENSE ?? "";
  const tawidhReceivableGlCode = mrbRoles.TAWIDH_RECEIVABLE ?? "";
  const tawidhRecoveryIncomeGlCode = mrbRoles.TAWIDH_RECOVERY_INCOME ?? "";
  const badDebtRecoveryGlCode = mrbRoles.BAD_DEBT_RECOVERY ?? "";

  const lifecycleBalances = {
    provisionExpenseGlCode,
    provisionExpenseMinor: readBal(provisionExpenseGlCode),
    writeOffExpenseGlCode,
    writeOffExpenseMinor: readBal(writeOffExpenseGlCode),
    tawidhReceivableGlCode,
    tawidhReceivableMinor: readBal(tawidhReceivableGlCode),
    tawidhRecoveryIncomeGlCode,
    tawidhRecoveryIncomeMinor: readBal(tawidhRecoveryIncomeGlCode),
    badDebtRecoveryGlCode,
    badDebtRecoveryMinor: readBal(badDebtRecoveryGlCode),
  };

  const salamAdvanceGlCode = slmRoles.SALAM_ADVANCE ?? "";
  const salamInventoryGlCode = slmRoles.SALAM_INVENTORY ?? "";
  const specControlGlCode = slmRoles.SALAM_SPEC_CONTROL ?? "";
  const specMemoGlCode = slmRoles.SALAM_SPEC_MEMO ?? "";
  const multiAssetBridgeGlCode = slmRoles.MULTI_ASSET_BRIDGE ?? "";

  const salamControlBalances = {
    salamAdvanceGlCode,
    salamAdvanceMinor: readBal(salamAdvanceGlCode, "USD").toString(10),
    salamInventoryGlCode,
    salamInventoryMinor: readBal(salamInventoryGlCode, "USD").toString(10),
    specControlGlCode,
    specControlMinor: readBal(specControlGlCode, "SPEC_UNIT").toString(10),
    specMemoGlCode,
    specMemoMinor: readBal(specMemoGlCode, "SPEC_UNIT").toString(10),
    multiAssetBridgeGlCode,
    multiAssetBridgeUsdMinor: readBal(multiAssetBridgeGlCode, "USD").toString(10),
    multiAssetBridgeSpecMinor: readBal(
      multiAssetBridgeGlCode,
      "SPEC_UNIT"
    ).toString(10),
  };

  const tradingGainGlCode = slmRoles.SALAM_TRADING_GAIN ?? "";
  const operatingLossGlCode = slmRoles.OPERATING_LOSS_EXPENSE ?? "";
  const cashVaultGlCode = slmRoles.FUND_SOURCE ?? "";
  const correspondentBankGlCode =
    slmProduct?.paymentTypeOverrides?.WIRE ?? cashVaultGlCode;

  const salamPartBBalances = {
    tradingGainGlCode,
    tradingGainMinor: readBal(tradingGainGlCode, "USD").toString(10),
    operatingLossGlCode,
    operatingLossMinor: readBal(operatingLossGlCode, "USD").toString(10),
    correspondentBankGlCode,
    correspondentBankMinor: readBal(correspondentBankGlCode, "USD").toString(10),
    cashVaultGlCode,
    cashVaultMinor: readBal(cashVaultGlCode, "USD").toString(10),
  };

  const officeLots = allInventoryLots.filter((l) => l.officeId === ctx.officeId);
  const activeCustomers = parties
    .filter((p) => p.partyType === "CUSTOMER" && p.kycStatus === "ACTIVE")
    .map((p) => ({
      partyId: p.partyId,
      legalName: p.legalName,
      officeId: p.officeId,
      solvencyStatus: p.solvencyStatus,
      singleObligorOverrideLimitMinor: p.singleObligorOverrideLimitMinor,
    }));

  const eligibleSalamSellers = parties
    .filter(
      (p) =>
        p.kycStatus === "ACTIVE" &&
        (p.partyType === "CUSTOMER" ||
          (p.partyType === "SUPPLIER" &&
            p.supplierProfile?.verificationStatus === "VERIFIED"))
    )
    .map((p) => ({
      partyId: p.partyId,
      legalName: p.legalName,
      partyType: p.partyType,
    }));

  const depositAccounts = allDepositAccounts
    .filter((a) => a.assetCode === "USD" && a.status === "ACTIVE")
    .map((a) => ({
      accountId: a.accountId,
      accountNumber: a.accountNumber,
      partyId: a.partyId,
      availableBalanceMinor: a.availableBalanceMinor,
      ledgerBalanceMinor: a.ledgerBalanceMinor,
      status: a.status,
    }));

  const openTellerSessions = allTellerSessions
    .filter((s) => s.status === "OPEN")
    .map((s) => ({
      sessionId: s.sessionId,
      tellerUserId: s.tellerUserId,
      expectedCashMinor: s.expectedCashMinor,
      businessDate: s.businessDate,
    }));

  const defaultFirstDueDate = addMonthsClamped(ctx.businessDate, 1);
  const defaultSalamMaturityDate = addMonthsClamped(ctx.businessDate, 3);

  return serializeBigInts({
    tenantId: ctx.tenantId,
    epochId: ctx.epochId,
    officeId: ctx.officeId,
    actorId: ctx.actorId,
    role: ctx.role,
    businessDate: ctx.businessDate,
    dayStatus: ctx.dayStatus,
    defaultFirstDueDate,
    defaultSalamMaturityDate,
    murabahaAccountingRegime: mrbProduct?.accountingRegime ?? "ACCRUAL_PERIODIC",
    murabahaProductStatus: mrbProduct?.status ?? "ACTIVE",
    contracts,
    installments,
    transactions,
    inventoryLots: officeLots,
    activeCustomers,
    eligibleSalamSellers,
    depositAccounts,
    openTellerSessions,
    overpaymentSuspenseGlCode,
    overpaymentSuspenseMinor: readBal(overpaymentSuspenseGlCode).toString(10),
    controlBalances,
    overdueEvents,
    lifecycleBalances,
    salamContracts,
    salamDeliveries,
    salamControlBalances,
    salamSpotSales,
    salamPartBBalances,
    partialLoadErrors,
  });
}
