"use client";

import { useEffect, useState } from "react";
import { ArrowLeft, ArrowRight, Building2, CheckCircle2, ShieldCheck } from "lucide-react";
import {
  BSS_MALANG_OFFICES,
  BSS_ROLES,
  type BssMalangOffice,
  type BssRoleDefinition,
} from "./bss-directory";
import { useBssSession } from "./BssSessionContext";

interface BssWelcomeFlowProps {
  onKernelSync: (role: BssRoleDefinition, office: BssMalangOffice) => void;
  children: React.ReactNode;
}

export function BssWelcomeFlow({ onKernelSync, children }: BssWelcomeFlowProps) {
  const {
    state,
    hydrated,
    activeRole,
    activeOffice,
    setStep,
    setCredentials,
    selectRoleAndOffice,
  } = useBssSession();

  const [nameInput, setNameInput] = useState(state.fullName || "");
  const [emailInput, setEmailInput] = useState(state.email || "");
  const [pickedRole, setPickedRole] = useState(activeRole.code);
  const [pickedOffice, setPickedOffice] = useState(activeOffice.code);

  useEffect(() => {
    if (!hydrated) return;
    setNameInput(state.fullName || "");
    setEmailInput(state.email || "");
    setPickedRole(activeRole.code);
    setPickedOffice(activeOffice.code);
  }, [hydrated, state.step, state.fullName, state.email, activeRole.code, activeOffice.code]);

  if (!hydrated) {
    return <div className="min-h-[60vh] w-full bg-[#F8F9FA]" aria-hidden="true" />;
  }

  // When signed in and in workspace mode, render the clean 12-app launcher
  if (state.signedIn && state.step === "workspace") {
    return <>{children}</>;
  }

  // Step 0: Warm Introductory Malang Welcome Page
  if (state.step === "welcome") {
    return (
      <div className="mx-auto w-full max-w-[1040px] py-8 sm:py-10">
        <div className="grid grid-cols-1 items-center gap-8 lg:grid-cols-12">
          <div className="space-y-4 lg:col-span-7">
            <span className="inline-flex items-center gap-1.5 rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-3 py-1 text-[11.5px] font-semibold text-[#0A5C56]">
              Malang, East Java · Educational Islamic Banking Lab
            </span>
            <h1 className="font-display text-3xl font-bold tracking-tight text-black sm:text-[34px] sm:leading-[1.18]">
              Experience Real{" "}
              <span className="text-[#0F4C3A]">Indonesian Islamic Banking</span>{" "}
              From the Inside
            </h1>
            <p className="max-w-xl text-[14.5px] leading-relaxed text-[#495057]">
              Welcome to <strong>Bank Syariah Simulator (BSS)</strong> — an
              interactive core banking laboratory inspired by Malang&apos;s
              Islamic banking network. Practice authentic{" "}
              <strong>DSN-MUI 2026</strong> contracts,{" "}
              <strong>PSAK 401–413</strong> accounting, and real Four-Eyes
              branch governance across 14 banking roles.
            </p>
            <div className="flex flex-wrap items-center gap-3 pt-1">
              <button
                type="button"
                onClick={() => setStep("signin")}
                className="inline-flex h-10 items-center gap-2 rounded-lg bg-[#0F4C3A] px-5 text-[13px] font-semibold text-white transition-colors hover:bg-[#0A382A]"
              >
                <span>Sign In with Email to Begin</span>
                <ArrowRight className="h-4 w-4" aria-hidden="true" />
              </button>
              <button
                type="button"
                onClick={() => {
                  setCredentials("Dr. Alfian (Demo)", "bm@bss-malang.id");
                  selectRoleAndOffice("BM", "KC-MLG-KLOJEN", onKernelSync);
                }}
                className="inline-flex h-10 items-center rounded-lg border border-[#CED4DA] bg-white px-4 text-[13px] font-medium text-[#212529] transition-colors hover:bg-[#F1F3F5]"
              >
                Quick Demo: Branch Manager
              </button>
            </div>
            <p className="text-xs text-[#5B646C]">
              Your permissions, branch authority (<em>BWMP</em>), and visible
              applications adapt automatically after signing in and choosing
              your role.
            </p>
          </div>

          <div className="relative overflow-hidden rounded-2xl bg-gradient-to-br from-[#0F4C3A] via-[#0A382A] to-[#124E46] p-6 text-white shadow-lg lg:col-span-5">
            <div className="text-[11px] font-semibold uppercase tracking-wider text-[#A7F3D0]">
              BSS Malang Network · WIB (UTC+7)
            </div>
            <h2 className="mt-2 font-display text-lg font-semibold text-white">
              Built for Students, Lecturers &amp; Practitioners
            </h2>
            <p className="mt-1.5 text-xs leading-relaxed text-white/80">
              From Klojen&apos;s commercial corridor and Lowokwaru&apos;s
              university hub to Batu&apos;s highland agro Salam desk.
            </p>
            <div className="mt-5 grid grid-cols-3 gap-2.5">
              <div className="rounded-lg border border-white/15 bg-white/10 p-3">
                <div className="font-mono text-lg font-bold mizan-tabular">14</div>
                <div className="text-[10.5px] text-white/75">BUS Roles</div>
              </div>
              <div className="rounded-lg border border-white/15 bg-white/10 p-3">
                <div className="font-mono text-lg font-bold mizan-tabular">12</div>
                <div className="text-[10.5px] text-white/75">Isolated Apps</div>
              </div>
              <div className="rounded-lg border border-white/15 bg-white/10 p-3">
                <div className="font-mono text-lg font-bold mizan-tabular">6</div>
                <div className="text-[10.5px] text-white/75">Malang Offices</div>
              </div>
            </div>
            <div className="mt-4 rounded-lg bg-black/20 px-3 py-2 text-[11px] text-[#D1FAE5]">
              KP Ijen · KC Klojen · KCP Soetta · Sengkaling · Batu · Kepanjen
            </div>
          </div>
        </div>

        {/* 3 Core Pillars */}
        <div className="mt-9 grid grid-cols-1 gap-4 md:grid-cols-3">
          <div className="rounded-xl border border-[#DEE2E6] bg-white p-5">
            <div className="mb-3 flex h-9 w-9 items-center justify-center rounded-lg bg-[#E6F4F1] font-mono text-sm font-bold text-[#0F4C3A]">
              §
            </div>
            <h3 className="text-sm font-semibold text-black">
              DSN-MUI Shariah Compliance (2026)
            </h3>
            <p className="mt-1.5 text-xs leading-relaxed text-[#495057]">
              Enforces prior ownership &amp; Wakalah before Murabaha signing,
              100% upfront Salam capital, segregated <em>Dana Kebajikan</em>,
              and 1:1 physical gold bullion custody (Fatwa 166 &amp; 167/2026).
            </p>
          </div>
          <div className="rounded-xl border border-[#DEE2E6] bg-white p-5">
            <div className="mb-3 flex h-9 w-9 items-center justify-center rounded-lg bg-[#E6F4F1] font-mono text-xs font-bold text-[#0F4C3A]">
              401
            </div>
            <h3 className="text-sm font-semibold text-black">
              PSAK 401–413 &amp; OJK Kolektibilitas
            </h3>
            <p className="mt-1.5 text-xs leading-relaxed text-[#495057]">
              Authentic Islamic balance sheet separating <em>Wadiah</em>{" "}
              liabilities from <em>Dana Syirkah Temporer</em>, deferred Murabaha
              margin, and real POJK 2/2022 <em>Kol 1–5</em> asset quality.
            </p>
          </div>
          <div className="rounded-xl border border-[#DEE2E6] bg-white p-5">
            <div className="mb-3 flex h-9 w-9 items-center justify-center rounded-lg bg-[#FAF4E6] font-mono text-xs font-bold text-[#6B4500]">
              4E
            </div>
            <h3 className="text-sm font-semibold text-black">
              Real Branch Four-Eyes Governance
            </h3>
            <p className="mt-1.5 text-xs leading-relaxed text-[#495057]">
              Step into any of 14 real roles — from <em>Account Officer</em> and{" "}
              <em>ADK Legal</em> to <em>BOSM</em>, <em>Branch Manager</em>, and{" "}
              <em>DPS</em> — with configurable BWMP limits and dual-custody
              vault controls.
            </p>
          </div>
        </div>
      </div>
    );
  }

  // Step 1: Sign In with Full Name & Email
  if (state.step === "signin") {
    return (
      <div className="mx-auto flex min-h-[70vh] max-w-md items-center justify-center py-8">
        <div className="w-full rounded-xl border border-[#DEE2E6] bg-white p-7 shadow-sm">
          <span className="inline-flex items-center rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-2.5 py-0.5 text-[11px] font-semibold text-[#0A5C56]">
            Step 1 of 2 · Sign In
          </span>
          <h2 className="mt-3 font-display text-xl font-semibold text-black">
            Sign In to Bank Syariah Simulator
          </h2>
          <p className="mt-1 text-xs text-[#495057]">
            Enter your name and institutional email. Next, you&apos;ll choose
            your operational role and Malang branch.
          </p>

          <form
            className="mt-5 space-y-4"
            onSubmit={(e) => {
              e.preventDefault();
              setCredentials(
                nameInput || "Omar Al-Mansoor",
                emailInput || "omar@bss-malang.id"
              );
            }}
          >
            <div>
              <label
                htmlFor="bss-name"
                className="mb-1 block text-xs font-semibold text-[#495057]"
              >
                Full Name
              </label>
              <input
                id="bss-name"
                type="text"
                required
                value={nameInput}
                onChange={(e) => setNameInput(e.target.value)}
                placeholder="e.g. Omar Al-Mansoor"
                className="h-10 w-full rounded-md border border-[#CED4DA] bg-white px-3 text-sm text-[#212529] outline-none focus:border-[#0F4C3A]"
              />
            </div>

            <div>
              <label
                htmlFor="bss-email"
                className="mb-1 block text-xs font-semibold text-[#495057]"
              >
                Email Address
              </label>
              <input
                id="bss-email"
                type="email"
                required
                value={emailInput}
                onChange={(e) => setEmailInput(e.target.value)}
                placeholder="e.g. name@bss-malang.id"
                className="h-10 w-full rounded-md border border-[#CED4DA] bg-white px-3 font-mono text-sm text-[#212529] outline-none focus:border-[#0F4C3A]"
              />
            </div>

            <div className="flex items-center gap-2 pt-2">
              <button
                type="button"
                onClick={() => setStep("welcome")}
                className="inline-flex h-10 items-center gap-1.5 rounded-md border border-[#CED4DA] bg-white px-3.5 text-xs font-medium text-[#212529] hover:bg-[#F1F3F5]"
              >
                <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
                Back
              </button>
              <button
                type="submit"
                className="inline-flex h-10 flex-1 items-center justify-center gap-2 rounded-md bg-[#0F4C3A] px-4 text-xs font-semibold text-white hover:bg-[#0A382A]"
              >
                <span>Continue to Role Selection</span>
                <ArrowRight className="h-3.5 w-3.5" aria-hidden="true" />
              </button>
            </div>
          </form>
        </div>
      </div>
    );
  }

  // Step 2: Choose 1 of 14 Authentic Indonesian Bank Roles + Malang Office
  return (
    <div className="mx-auto max-w-[820px] py-6">
      <div className="rounded-xl border border-[#DEE2E6] bg-white p-6 shadow-sm">
        <span className="inline-flex items-center rounded-full border border-[#B2DFDB] bg-[#E6F4F1] px-2.5 py-0.5 text-[11px] font-semibold text-[#0A5C56]">
          Step 2 of 2 · Role &amp; Malang Branch Assignment
        </span>
        <h2 className="mt-2.5 font-display text-xl font-semibold text-black">
          Choose Your Indonesian Islamic Bank Role
        </h2>
        <p className="mt-1 text-xs text-[#495057]">
          Signed in as <strong>{state.fullName || "Participant"}</strong> (
          <span className="font-mono">{state.email || "user@bss-malang.id"}</span>
          ). Select one of the 14 authentic BUS roles and your Malang office:
        </p>

        {/* Malang Office Selector */}
        <div className="mt-4">
          <label
            htmlFor="bss-malang-office"
            className="mb-1.5 flex items-center gap-1.5 text-xs font-semibold text-[#495057]"
          >
            <Building2 className="h-3.5 w-3.5 text-[#0F4C3A]" aria-hidden="true" />
            Malang Office (Parties &amp; Offices)
          </label>
          <select
            id="bss-malang-office"
            value={pickedOffice}
            onChange={(e) => setPickedOffice(e.target.value)}
            className="h-10 w-full rounded-md border border-[#CED4DA] bg-white px-3 text-xs font-medium text-[#212529] outline-none focus:border-[#0F4C3A]"
          >
            {BSS_MALANG_OFFICES.map((office) => (
              <option key={office.code} value={office.code}>
                {office.code} · {office.name} ({office.bwmpTier} —{" "}
                {office.defaultBwmpLimit})
              </option>
            ))}
          </select>
        </div>

        {/* 14 Roles Grid */}
        <div className="mt-4 grid max-h-[340px] grid-cols-1 gap-2 overflow-y-auto pr-1 sm:grid-cols-2">
          {BSS_ROLES.map((role) => {
            const selected = role.code === pickedRole;
            return (
              <button
                key={role.code}
                type="button"
                onClick={() => setPickedRole(role.code)}
                className={`rounded-lg border p-3 text-left transition-colors ${
                  selected
                    ? "border-[#0F4C3A] bg-[#E6F4F1] ring-1 ring-[#0F4C3A]"
                    : "border-[#DEE2E6] bg-white hover:border-[#0A5C56] hover:bg-[#F8F9FA]"
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-semibold text-black">
                    {role.name}
                  </span>
                  <span className="rounded-full border border-[#B2DFDB] bg-white px-2 py-0.5 text-[10px] font-semibold text-[#0A5C56]">
                    {role.lineOfDefense}
                  </span>
                </div>
                <p className="mt-1 text-[11px] leading-snug text-[#5B646C]">
                  {role.description}
                </p>
              </button>
            );
          })}
        </div>

        <div className="mt-5 flex flex-wrap items-center justify-between gap-3 border-t border-[#DEE2E6] pt-4">
          <div className="flex items-center gap-2">
            {state.signedIn && (
              <button
                type="button"
                onClick={() => setStep("workspace")}
                className="inline-flex h-9 items-center gap-1.5 rounded-md border border-[#CED4DA] bg-white px-3.5 text-xs font-medium text-[#212529] hover:bg-[#F1F3F5]"
              >
                <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
                Cancel
              </button>
            )}
            <button
              type="button"
              onClick={() => setStep("signin")}
              className="inline-flex h-9 items-center gap-1.5 rounded-md border border-[#CED4DA] bg-white px-3.5 text-xs font-medium text-[#212529] hover:bg-[#F1F3F5]"
            >
              Change Email
            </button>
          </div>
          <button
            type="button"
            onClick={() =>
              selectRoleAndOffice(pickedRole, pickedOffice, onKernelSync)
            }
            className="inline-flex h-9 items-center gap-2 rounded-md bg-[#0F4C3A] px-5 text-xs font-semibold text-white hover:bg-[#0A382A]"
          >
            <CheckCircle2 className="h-3.5 w-3.5" aria-hidden="true" />
            <span>{state.signedIn ? "Apply Role & Branch" : "Enter BSS Workspace"}</span>
          </button>
        </div>

        <div className="mt-3 flex items-center gap-1.5 text-[11px] text-[#5B646C]">
          <ShieldCheck className="h-3.5 w-3.5 text-[#0F4C3A]" aria-hidden="true" />
          <span>
            Enforces authentic Four-Eyes Maker-Checker separation and BWMP branch authority.
          </span>
        </div>
      </div>
    </div>
  );
}
