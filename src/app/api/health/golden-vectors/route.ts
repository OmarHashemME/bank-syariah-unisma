export const runtime = "nodejs";
export const dynamic = "force-dynamic";

import { NextResponse } from "next/server";
import { serializeBankingError } from "@/lib/errors";
import { serializeBigInts } from "@/lib/money";
import { runAllGoldenVectors } from "@/modules/demo/golden-vector-runner";

export async function GET(): Promise<NextResponse> {
  try {
    const report = runAllGoldenVectors();
    return NextResponse.json(serializeBigInts(report), {
      status: report.failed === 0 ? 200 : 500,
    });
  } catch (err: unknown) {
    return NextResponse.json(serializeBankingError(err), { status: 500 });
  }
}
