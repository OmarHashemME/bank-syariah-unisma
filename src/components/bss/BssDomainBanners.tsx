"use client";

import { Building2, Coins, Scale, ShieldCheck, Sprout } from "lucide-react";
import { BSS_MALANG_OFFICES, getOjkKolektibilitas } from "./bss-directory";

export function BssMurabahaComplianceBanner({
  selectedDpd,
}: {
  selectedDpd?: number;
}) {
  const kol =
    typeof selectedDpd === "number" ? getOjkKolektibilitas(selectedDpd) : null;

  return (
    <div className="mx-4 mt-3 rounded-xl border border-[#DEE2E6] bg-white px-4 py-3 shadow-2xs sm:mx-6">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          <span className="inline-flex items-center gap-1.5 rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-2.5 py-0.5 text-[11px] font-semibold text-[#0A5C56]">
            <Scale className="h-3.5 w-3.5" aria-hidden="true" />
            Murabaha · PSAK 402 (eks 102)
          </span>
          <span className="text-xs font-medium text-[#212529]">
            DSN-MUI: 04/2000 · 111/2017 (Wakalah/Qabd) · 17/2000 (Ta&apos;zir → Dana Kebajikan) · 23/2002 (Ibra&apos;) · 43/2004 (Ta&apos;widh)
          </span>
        </div>
        {kol && (
          <span
            className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-0.5 font-mono text-[11px] font-semibold mizan-tabular ${
              kol.tone === "success"
                ? "border-[#008818]/30 bg-[#008818]/10 text-[#008818]"
                : kol.tone === "warning"
                  ? "border-[#8A5A00]/30 bg-[#FAF4E6] text-[#6B4500]"
                  : "border-[#CB2F2F]/30 bg-[#CB2F2F]/10 text-[#CB2F2F]"
            }`}
          >
            <span>{kol.label}</span>
            <span>·</span>
            <span>PPKA {kol.ppkaRate}</span>
            {kol.isNpf && <span>· NPF</span>}
          </span>
        )}
      </div>

      {/* 5-Stage Authentic Indonesian Islamic Bank Financing Pipeline */}
      <div className="mt-2.5 flex flex-wrap items-center gap-1.5 text-[11px]">
        {[
          "1. AO Origination",
          "2. Risk 5C & SLIK OJK",
          "3. Komite Pembiayaan (BWMP)",
          "4. ADK Legal & BAST Qabd",
          "5. BO/CBS Droping",
        ].map((stage, idx) => (
          <span
            key={stage}
            className="inline-flex items-center rounded border border-[#DEE2E6] bg-[#F8F9FA] px-2 py-0.5 font-medium text-[#495057]"
          >
            {stage}
            {idx < 4 && (
              <span className="ml-1.5 text-[#ADB5BD]" aria-hidden="true">
                →
              </span>
            )}
          </span>
        ))}
      </div>
    </div>
  );
}

export function BssSalamComplianceBanner() {
  return (
    <div className="mx-4 mt-3 rounded-xl border border-[#B2DFDB] bg-[#E6F4F1]/60 px-4 py-3 shadow-2xs sm:mx-6">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          <span className="inline-flex items-center gap-1.5 rounded-full border border-[#0F4C3A]/30 bg-[#0F4C3A] px-2.5 py-0.5 text-[11px] font-semibold text-white">
            <Sprout className="h-3.5 w-3.5" aria-hidden="true" />
            Salam · PSAK 403 (eks 103) · Batu Highland Agro Desk
          </span>
          <span className="text-xs font-medium text-[#212529]">
            DSN-MUI 05/2000: 100% Upfront Ra&apos;sul Mal · Verified Muslam Fih Specs · No Late Penalty · Legally Separate Salam Paralel
          </span>
        </div>
        <span className="font-mono text-[11px] font-semibold text-[#0A5C56]">
          KCP-BATU-DIPO · Isolated Module
        </span>
      </div>
    </div>
  );
}

export function BssMalangOfficesBanner() {
  return (
    <div className="rounded-xl border border-[#DEE2E6] bg-white p-4 shadow-2xs">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <span className="inline-flex h-7 w-7 items-center justify-center rounded-lg bg-[#E6F4F1] text-[#0F4C3A]">
            <Building2 className="h-4 w-4" aria-hidden="true" />
          </span>
          <div>
            <div className="text-xs font-bold text-black">
              BSS Malang Raya Branch Hierarchy &amp; BWMP Authority Matrix
            </div>
            <div className="text-[11px] text-[#5B646C]">
              Service Hours: Mon–Thu 08:00–16:00 WIB · Fri 08:00–11:30 &amp; 13:00–16:00 WIB (Jumat Break)
            </div>
          </div>
        </div>
        <span className="rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-2.5 py-0.5 font-mono text-[10.5px] font-semibold text-[#0A5C56]">
          6 Malang Offices · POJK 5/2016
        </span>
      </div>

      <div className="mt-3 grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-3">
        {BSS_MALANG_OFFICES.map((office) => (
          <div
            key={office.code}
            className="rounded-lg border border-[#DEE2E6] bg-[#F8F9FA] px-3 py-2"
          >
            <div className="flex items-center justify-between gap-1">
              <span className="font-mono text-[11px] font-bold text-[#0F4C3A]">
                {office.code}
              </span>
              <span className="rounded bg-white px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#495057] border border-[#DEE2E6]">
                {office.bwmpTier}
              </span>
            </div>
            <div className="mt-0.5 text-xs font-semibold text-black">
              {office.shortName}
            </div>
            <div className="text-[10.5px] text-[#5B646C] truncate" title={office.addressAnchor}>
              {office.addressAnchor}
            </div>
            <div className="mt-1 flex items-center justify-between font-mono text-[10px] text-[#0A5C56]">
              <span>{office.defaultBwmpLimit}</span>
              <span>{office.code.startsWith("KP") ? "Area Head" : office.code.startsWith("KC-") ? "Branch (KC)" : "Sub-Branch"}</span>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

export function BssDepositsBullionBanner() {
  return (
    <div className="mx-4 mt-3 rounded-xl border border-[#8A5A00]/30 bg-[#FAF4E6] px-4 py-3 shadow-2xs sm:mx-6">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          <span className="inline-flex items-center gap-1.5 rounded-full border border-[#8A5A00]/35 bg-white px-2.5 py-0.5 text-[11px] font-semibold text-[#6B4500]">
            <Coins className="h-3.5 w-3.5 text-[#8A5A00]" aria-hidden="true" />
            DSN-MUI 166 &amp; 167/2026 Bullion 1:1 &amp; Rahn Emas
          </span>
          <span className="text-xs font-medium text-[#6B4500]">
            PSAK 401/405: Wadiah (Liabilitas) segregated from Mudharabah (Dana Syirkah Temporer) · Strict USD / GOLD_G unit isolation
          </span>
        </div>
        <span className="inline-flex items-center gap-1 rounded-full border border-[#8A5A00]/30 bg-white px-2.5 py-0.5 text-[10.5px] font-semibold text-[#6B4500]">
          <ShieldCheck className="h-3.5 w-3.5 text-[#0F4C3A]" aria-hidden="true" />
          Dual-Custody Khazanah (BOSM + Head Teller)
        </span>
      </div>
    </div>
  );
}
