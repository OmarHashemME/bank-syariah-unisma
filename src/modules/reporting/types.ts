import "server-only";
import type { AssetCode } from "@/lib/money";
import type {
  GlClassification,
  GlUsage,
  NormalSide,
} from "@/modules/ledger/types";
import type { ParAgingBucket } from "@/modules/contracts/murabaha-types";

export type ReportOfficeScope = string; // "ALL" or a specific officeId like "HO-001"

export interface GlBalanceSnapshot {
  glCode: string;
  assetCode: AssetCode;
  debitTotalMinor: bigint;
  creditTotalMinor: bigint;
}

export interface CoaAccountInput {
  glCode: string;
  name: string;
  parentId: string | null;
  classification: GlClassification;
  usage: GlUsage;
  normalSide: NormalSide;
}

export interface HierarchyRollupNode {
  glCode: string;
  name: string;
  parentId: string | null;
  classification: GlClassification;
  usage: GlUsage;
  normalSide: NormalSide;
  isContraAsset: boolean;
  ownDebitMinor: bigint;
  ownCreditMinor: bigint;
  ownNetBalanceMinor: bigint;
  ownSignedContributionMinor: bigint;
  debitTotalMinor: bigint;
  creditTotalMinor: bigint;
  netBalanceMinor: bigint;
  signedContributionMinor: bigint;
  children: HierarchyRollupNode[];
}

export interface AssetTrialBalanceSection {
  assetCode: AssetCode;
  rows: HierarchyRollupNode[];
  detailRows: HierarchyRollupNode[];
  totalDetailDebitsMinor: bigint;
  totalDetailCreditsMinor: bigint;
  deltaMinor: bigint;
  balanced: boolean;
}

export interface TrialBalanceReport {
  tenantId: string;
  epochId: string;
  businessDate: string;
  officeScope: ReportOfficeScope;
  generatedAtIso: string;
  sections: AssetTrialBalanceSection[];
  allAssetsBalanced: boolean;
}

export interface MultiAssetBalanceSchedule {
  goldVaultMinor: bigint; // 1110 GOLD_G (DR - CR)
  goldCustodyLiabMinor: bigint; // 2120 GOLD_G (CR - DR)
  goldHoldEscrowMinor: bigint; // 2130 GOLD_G (CR - DR)
  goldOpeningContraMinor: bigint; // 1930 GOLD_G (CR - DR)
  goldReserveCoverageOk: boolean; // 1110 >= 2120 + 2130
  goldExactClosureDeltaMinor: bigint; // 1110 - (2120 + 2130 + 1930_CR)
  salamSpecControlMinor: bigint; // 1225 SPEC_UNIT (DR - CR)
  salamSpecMemoMinor: bigint; // 9210 SPEC_UNIT (CR - DR)
  salamSpecClosureDeltaMinor: bigint; // 1225 - 9210
}

export interface ShariaBalanceSheetReport {
  tenantId: string;
  epochId: string;
  businessDate: string;
  officeScope: ReportOfficeScope;
  generatedAtIso: string;
  assetCode: "USD";
  assetTree: HierarchyRollupNode | null;
  liabilityTree: HierarchyRollupNode | null;
  equityAndDstTree: HierarchyRollupNode | null;
  grossAssetsMinor: bigint;
  contraAssetsMinor: bigint;
  netAssetsMinor: bigint;
  totalLiabilitiesMinor: bigint;
  charityPoolLiabilityMinor: bigint; // 2410 + 2420
  tempSyirkahFundsMinor: bigint; // 3100
  paidInEquityMinor: bigint; // 3200
  currentPeriodSurplusMinor: bigint; // 4000 - 5000
  totalRightHandSideMinor: bigint; // liabilities + 3100 + 3200 + (4000 - 5000)
  balanceSheetDeltaMinor: bigint; // netAssetsMinor - totalRightHandSideMinor
  balanced: boolean;
  multiAssetSchedule: MultiAssetBalanceSchedule;
}

export interface CharityFundsStatement {
  tazirPoolMinor: bigint; // 2410
  purificationPoolMinor: bigint; // 2420
  totalCharityFundsMinor: bigint; // 2410 + 2420
}

export interface IncomeStatementReport {
  tenantId: string;
  epochId: string;
  businessDate: string;
  officeScope: ReportOfficeScope;
  generatedAtIso: string;
  assetCode: "USD";
  incomeTree: HierarchyRollupNode | null;
  expenseTree: HierarchyRollupNode | null;
  totalOperatingIncomeMinor: bigint; // 4000
  totalOperatingExpenseMinor: bigint; // 5000
  netOperatingSurplusMinor: bigint; // 4000 - 5000
  charityExcludedVerified: boolean;
  charityFundsStatement: CharityFundsStatement;
}

export interface ParBucketSummary {
  bucket: ParAgingBucket;
  rateBps: number;
  contractCount: number;
  grossPrincipalMinor: bigint;
  requiredProvisionMinor: bigint;
  bookedAllowanceMinor: bigint;
}

export interface ParAgingReport {
  tenantId: string;
  epochId: string;
  businessDate: string;
  officeScope: ReportOfficeScope;
  generatedAtIso: string;
  assetCode: "USD";
  buckets: ParBucketSummary[];
  totalActiveContracts: number;
  totalGrossPrincipalMinor: bigint;
  totalRequiredProvisionMinor: bigint;
  totalBookedSubledgerAllowanceMinor: bigint;
  glAllowance1310Minor: bigint;
  allowanceVarianceMinor: bigint;
  allowanceReconciled: boolean;
}

export interface ReconciliationRow {
  rowNumber: number;
  checkCode: string;
  label: string;
  glCode: string;
  assetCode: AssetCode;
  normalSide: NormalSide;
  subledgerSource: string;
  glBalanceMinor: bigint;
  subledgerTotalMinor: bigint;
  varianceMinor: bigint;
  absVarianceMinor: bigint;
  passed: boolean;
  note: string | null;
}

export interface ReconciliationAuditReport {
  tenantId: string;
  epochId: string;
  businessDate: string;
  officeScope: ReportOfficeScope;
  generatedAtIso: string;
  rows: ReconciliationRow[];
  passedCount: number;
  totalCount: number;
  maxAbsVarianceMinor: bigint;
  allPassed: boolean;
  lossAllowanceSubledgerCheck: ReconciliationRow;
  goldHoldEscrowCheck: {
    glHoldGoldMinor: bigint;
    subledgerHoldGoldMinor: bigint;
    varianceMinor: bigint;
    passed: boolean;
  };
  salamSpecMemoCheck: {
    glSpecControl1225Minor: bigint;
    glSpecMemo9210Minor: bigint;
    varianceMinor: bigint;
    passed: boolean;
  };
  goldReserveCoverageOk: boolean;
  goldReserveDetail: {
    vaultGoldMinor: bigint;
    custodyGoldMinor: bigint;
    holdEscrowGoldMinor: bigint;
    openingContraGoldMinor: bigint;
    coverageOk: boolean;
    exactClosureDeltaMinor: bigint;
  };
  bridgeMultiAssetCheck: {
    usdMinor: bigint;
    goldMinor: bigint;
    specMinor: bigint;
    allZero: boolean;
  };
}
