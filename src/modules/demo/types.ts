import "server-only";
import type { AssetCode } from "@/lib/money";
import type { ReportOfficeScope } from "@/modules/reporting/types";

export interface InvariantSubledgerCheck {
  readonly rowNumber: number;
  readonly checkCode: string;
  readonly label: string;
  readonly glCode: string;
  readonly assetCode: AssetCode;
  readonly glBalanceMinor: string;
  readonly subledgerTotalMinor: string;
  readonly varianceMinor: string;
  readonly passed: boolean;
  readonly note: string | null;
}

export interface InvariantsHealthReport {
  readonly ok: boolean;
  readonly status: "PASS" | "FAIL";
  readonly epochId: string;
  readonly officeScope: ReportOfficeScope;
  readonly businessDate: string;
  readonly auditRowsPassed: number;
  readonly totalAuditRows: number;
  readonly subledgerChecks: InvariantSubledgerCheck[];
  readonly maxVariance: bigint;
  readonly trialBalanceDeltaByAsset: {
    readonly USD: bigint;
    readonly GOLD_G: bigint;
    readonly SPEC_UNIT: bigint;
  };
  readonly balanceSheetDeltaUsd: bigint;
  readonly goldReserveCoverageOk: boolean;
  readonly goldExactClosureDelta: bigint;
  readonly salamSpecClosureDelta: bigint;
  readonly salamBridgeResidualUsd: bigint;
  readonly charityPoolBalanceUsd: bigint;
  readonly charityExcludedFromIncome: boolean;
  readonly recognizedMarginUsd: bigint;
  readonly lossAllowanceVarianceUsd: bigint;
  readonly auditHashChainValid: boolean;
  readonly auditEntriesChecked: number;
  readonly auditChainBrokenReason: string | null;
  readonly checkedAtIso: string;
}

export interface GoldenSeedSummary {
  readonly previousEpochId: string;
  readonly epochId: string;
  readonly businessDate: string;
  readonly cobDate: string;
  readonly dateEpoch: number;
  readonly version: number;
  readonly coaSeeded: number;
  readonly productsSeeded: number;
  readonly officesSeeded: number;
  readonly partiesCreated: string[];
  readonly pendingApprovalCommandId: string;
  readonly pendingApprovalCommandKey: string;
  readonly tellerSessionId: string;
  readonly poId: string;
  readonly murabahaContractId: string;
  readonly salamContractId: string;
  readonly salamLotId: string;
  readonly depositAccountIds: {
    readonly aminaUsd: string;
    readonly budiUsd: string;
    readonly citraUsd: string;
    readonly aminaGold: string;
  };
  readonly poolPositionIds: string[];
  readonly invariants: InvariantsHealthReport;
}
