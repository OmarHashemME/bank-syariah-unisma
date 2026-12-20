export const runtime = "nodejs";
export const dynamic = "force-dynamic";

import { NextRequest, NextResponse } from "next/server";
import { DEFAULT_TENANT_ID, getExecutionContext } from "@/lib/context";
import { BankingError, serializeBankingError } from "@/lib/errors";
import { serializeBigInts } from "@/lib/money";
import { runInvariantsCheck } from "@/modules/demo/golden-seeder";
import { validateReportRequest } from "@/modules/reporting/statements-service";

export async function GET(req: NextRequest): Promise<NextResponse> {
  try {
    const rawScope = req.nextUrl.searchParams.get("officeScope");
    const officeScope = rawScope && rawScope.trim().length > 0 ? rawScope.trim() : "ALL";
    validateReportRequest({ officeScope });

    const ctx = await getExecutionContext(DEFAULT_TENANT_ID);
    const report = await runInvariantsCheck(ctx, officeScope);

    return NextResponse.json(serializeBigInts(report), {
      status: report.ok ? 200 : 500,
    });
  } catch (err: unknown) {
    if (err instanceof BankingError) {
      return NextResponse.json(serializeBankingError(err), {
        status: err.httpStatus,
      });
    }
    return NextResponse.json(serializeBankingError(err), { status: 500 });
  }
}
