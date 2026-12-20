// Client-safe domain catalog for Bank Syariah Simulator (BSS) — Malang Edition.
// Maps all 14 authentic Indonesian Islamic Bank (BUS) roles and 6 Malang branch nodes
// onto the locked backend kernel without modifying src/lib/** or src/modules/**.

export type BssKernelActorId =
  | "maker_omar"
  | "checker_sarah"
  | "admin_root"
  | "teller_ali"
  | "auditor_nina";

export type BssKernelRole = "MAKER" | "CHECKER" | "ADMIN" | "TELLER" | "AUDITOR";

export interface BssRoleDefinition {
  readonly code: string;
  readonly name: string;
  readonly indonesianTitle: string;
  readonly lineOfDefense: string;
  readonly description: string;
  readonly defaultEmail: string;
  readonly kernelActorId: BssKernelActorId;
  readonly kernelRole: BssKernelRole;
  readonly focusAppIds: readonly string[];
}

export const BSS_ROLES: readonly BssRoleDefinition[] = [
  {
    code: "AO",
    name: "Account Officer (AO)",
    indonesianTitle: "Account Officer / Relationship Manager",
    lineOfDefense: "1st Line · Business",
    description: "Origination, 5C screening & Murabaha/Salam input (cannot approve or disburse).",
    defaultEmail: "ao@bss-malang.id",
    kernelActorId: "maker_omar",
    kernelRole: "MAKER",
    focusAppIds: ["murabaha", "salam", "parties", "procurement"],
  },
  {
    code: "RISK",
    name: "Analis Pembiayaan (Risk)",
    indonesianTitle: "Analis Pembiayaan / Financing Risk",
    lineOfDefense: "2nd Line · Risk",
    description: "Independent 5C, SLIK OJK, FTV/LTV & Sharia contract risk opinion.",
    defaultEmail: "risk@bss-malang.id",
    kernelActorId: "checker_sarah",
    kernelRole: "CHECKER",
    focusAppIds: ["risk", "murabaha", "salam", "reports"],
  },
  {
    code: "BM",
    name: "Branch Manager (KC)",
    indonesianTitle: "Kepala Cabang (BM / Pinca)",
    lineOfDefense: "1st Line · KC Lead",
    description: "Chairs KC Komite Pembiayaan within Tier-3 BWMP; oversees NPF & branch KPIs.",
    defaultEmail: "bm@bss-malang.id",
    kernelActorId: "checker_sarah",
    kernelRole: "CHECKER",
    focusAppIds: ["governance", "murabaha", "salam", "parties", "reports"],
  },
  {
    code: "SBM",
    name: "Sub-Branch Manager (KCP)",
    indonesianTitle: "Pemimpin KCP (SBM / Pimcapem)",
    lineOfDefense: "1st Line · KCP Lead",
    description: "Leads KCP retail/micro targets under Tier-2 BWMP or escalates to KC/Area.",
    defaultEmail: "sbm@bss-malang.id",
    kernelActorId: "checker_sarah",
    kernelRole: "CHECKER",
    focusAppIds: ["governance", "murabaha", "salam", "parties"],
  },
  {
    code: "ADK",
    name: "ADK Legal & Taksasi",
    indonesianTitle: "Administrasi Pembiayaan & Legal",
    lineOfDefense: "Support · Pre-Droping",
    description: "Collateral appraisal (Taksasi), akad binding & SP3 disbursement release gate.",
    defaultEmail: "adk@bss-malang.id",
    kernelActorId: "checker_sarah",
    kernelRole: "CHECKER",
    focusAppIds: ["murabaha", "salam", "procurement", "governance"],
  },
  {
    code: "BOSM",
    name: "BOSM (Ops Manager)",
    indonesianTitle: "Branch Operations & Service Manager",
    lineOfDefense: "1st Line · Ops Control",
    description: "Vault dual-custody (kunci kombinasi), Maker-Checker release & EOD WIB close.",
    defaultEmail: "bosm@bss-malang.id",
    kernelActorId: "checker_sarah",
    kernelRole: "CHECKER",
    focusAppIds: ["deposits", "governance", "accounting", "products"],
  },
  {
    code: "HT",
    name: "Head Teller",
    indonesianTitle: "Head Teller / Penyelia Kas",
    lineOfDefense: "1st Line · Cash Lead",
    description: "Holds vault kunci panjang, approves over-limit teller cash & daily vault balancing.",
    defaultEmail: "hteller@bss-malang.id",
    kernelActorId: "teller_ali",
    kernelRole: "TELLER",
    focusAppIds: ["deposits", "accounting"],
  },
  {
    code: "TLR",
    name: "Teller",
    indonesianTitle: "Teller / Layanan Kas",
    lineOfDefense: "1st Line · Front Cash",
    description: "Executes Wadiah/Mudharabah cash & GOLD_G bullion 1:1 counter transactions.",
    defaultEmail: "teller@bss-malang.id",
    kernelActorId: "teller_ali",
    kernelRole: "TELLER",
    focusAppIds: ["deposits"],
  },
  {
    code: "CS",
    name: "Customer Service (CS)",
    indonesianTitle: "Customer Service / Onboarding",
    lineOfDefense: "1st Line · Front Office",
    description: "CIF creation, KYC/CDD verification, account opening & customer complaints.",
    defaultEmail: "cs@bss-malang.id",
    kernelActorId: "maker_omar",
    kernelRole: "MAKER",
    focusAppIds: ["parties", "deposits"],
  },
  {
    code: "BO",
    name: "Back Office (CBS)",
    indonesianTitle: "Back Office / Operasional CBS",
    lineOfDefense: "1st Line · Non-Cash",
    description: "Clearing (BI-FAST/RTGS), GL overbooking & financing droping execution.",
    defaultEmail: "bo@bss-malang.id",
    kernelActorId: "maker_omar",
    kernelRole: "MAKER",
    focusAppIds: ["accounting", "deposits", "pools", "products"],
  },
  {
    code: "COL",
    name: "Collection & Remedial",
    indonesianTitle: "Collection & Recovery Officer",
    lineOfDefense: "Asset Quality",
    description: "Monitors DPD aging (Kol 1–5), SP 1/2/3 warnings & NPF restructuring.",
    defaultEmail: "remedial@bss-malang.id",
    kernelActorId: "maker_omar",
    kernelRole: "MAKER",
    focusAppIds: ["risk", "murabaha", "salam", "reports"],
  },
  {
    code: "RBC",
    name: "Regional Control (RBC)",
    indonesianTitle: "Regional Business Control & Kepatuhan Syariah",
    lineOfDefense: "2nd Line · Compliance",
    description: "Monitors Malang area branch exceptions & POJK 2/2024 Sharia compliance.",
    defaultEmail: "rbc@bss-malang.id",
    kernelActorId: "auditor_nina",
    kernelRole: "AUDITOR",
    focusAppIds: ["dps", "governance", "reports"],
  },
  {
    code: "SKAI",
    name: "SKAI (Internal Audit)",
    indonesianTitle: "Satuan Kerja Audit Intern (POJK 1/2019)",
    lineOfDefense: "3rd Line · Audit",
    description: "Read-only CBS audit trail, hash-chain verification & Segregation of Duties review.",
    defaultEmail: "skai@bss-malang.id",
    kernelActorId: "auditor_nina",
    kernelRole: "AUDITOR",
    focusAppIds: ["dps", "accounting", "reports", "governance"],
  },
  {
    code: "DPS",
    name: "Dewan Pengawas Syariah",
    indonesianTitle: "Dewan Pengawas Syariah (DPS · Min 3 Members)",
    lineOfDefense: "Board · Shariah",
    description: "DSN-MUI 2026 Fatwa oversight, akad sign-off & monthly Sharia audit (POJK 2/2024).",
    defaultEmail: "dps@bss-malang.id",
    kernelActorId: "auditor_nina",
    kernelRole: "AUDITOR",
    focusAppIds: ["dps", "murabaha", "salam", "deposits", "reports"],
  },
] as const;

export interface BssMalangOffice {
  readonly code: string;
  readonly name: string;
  readonly shortName: string;
  readonly depth: 0 | 1 | 2;
  readonly addressAnchor: string;
  readonly focus: string;
  readonly bwmpTier: string;
  readonly defaultBwmpLimit: string;
  readonly scopeMode: "INSTITUTION_WIDE" | "OFFICE_SUBTREE" | "EXACT_OFFICE";
  readonly kernelOfficeId: "HO-001" | "BR-002" | "TR-003";
}

export const BSS_MALANG_OFFICES: readonly BssMalangOffice[] = [
  {
    code: "KP-MLG-IJEN",
    name: "Kantor Area Malang — Ijen / Letjen Sutoyo",
    shortName: "KP Malang Ijen",
    depth: 0,
    addressAnchor: "Jl. Letjen Sutoyo / Ijen Boulevard, Lowokwaru, Kota Malang",
    focus: "Executive, DPS (3+ Members), SKAI & Regional Business Control (RBC)",
    bwmpTier: "BWMP Tier 4",
    defaultBwmpLimit: "Komite Pusat",
    scopeMode: "INSTITUTION_WIDE",
    kernelOfficeId: "HO-001",
  },
  {
    code: "KC-MLG-KLOJEN",
    name: "KC Malang Klojen (Suprapto / Kertanegara)",
    shortName: "KC Malang Klojen",
    depth: 1,
    addressAnchor: "Jl. Jaksa Agung Suprapto & Jl. Kertanegara, Klojen, Kota Malang",
    focus: "Main Commercial Branch · Khazanah Dual Custody · BM + BOSM",
    bwmpTier: "BWMP Tier 3",
    defaultBwmpLimit: "Rp 5.0B",
    scopeMode: "OFFICE_SUBTREE",
    kernelOfficeId: "HO-001",
  },
  {
    code: "KCP-MLG-SOETTA",
    name: "KCP Malang Soekarno-Hatta (Lowokwaru)",
    shortName: "KCP Soekarno-Hatta",
    depth: 2,
    addressAnchor: "Jl. Soekarno Hatta, Jatimulyo / Mojolangu, Lowokwaru, Kota Malang",
    focus: "Kota Pendidikan · University, Payroll & Student/UMKM Hub",
    bwmpTier: "BWMP Tier 2",
    defaultBwmpLimit: "Rp 1.5B",
    scopeMode: "EXACT_OFFICE",
    kernelOfficeId: "BR-002",
  },
  {
    code: "KCP-MLG-SENGKALING",
    name: "KCP Malang Sengkaling — Dinoyo (Dau)",
    shortName: "KCP Sengkaling",
    depth: 2,
    addressAnchor: "Jl. Raya Mulyoagung, Jetis, Kec. Dau, Malang",
    focus: "Western Campus Corridor & Urban Retail Financing",
    bwmpTier: "BWMP Tier 2",
    defaultBwmpLimit: "Rp 1.0B",
    scopeMode: "EXACT_OFFICE",
    kernelOfficeId: "BR-002",
  },
  {
    code: "KCP-BATU-DIPO",
    name: "KCP Batu Diponegoro (Highland Agro)",
    shortName: "KCP Batu Diponegoro",
    depth: 2,
    addressAnchor: "Jl. Diponegoro, Kota Batu, Malang Raya",
    focus: "Highland Agriculture & Horticulture — Dedicated Salam Commodity Desk",
    bwmpTier: "BWMP Tier 2",
    defaultBwmpLimit: "Rp 1.2B",
    scopeMode: "EXACT_OFFICE",
    kernelOfficeId: "TR-003",
  },
  {
    code: "KCP-MLG-KEPANJEN",
    name: "KCP Malang Kepanjen (South Malang)",
    shortName: "KCP Kepanjen",
    depth: 2,
    addressAnchor: "Jl. Ahmad Yani / Ardirejo, Kepanjen, Kabupaten Malang",
    focus: "Kabupaten Malang Regional Trade & SME Financing Desk",
    bwmpTier: "BWMP Tier 2",
    defaultBwmpLimit: "Rp 1.0B",
    scopeMode: "EXACT_OFFICE",
    kernelOfficeId: "BR-002",
  },
] as const;

export interface BssAppTile {
  readonly id: string;
  readonly name: string;
  readonly href: string;
  readonly iconKey: string;
  readonly badge?: string;
  readonly badgeTone?: "emerald" | "gold" | "red";
  readonly subtitle: string;
  readonly standardTag: string;
}

// Option B: 12 strictly separated independent applications (zero Murabaha/Salam overlap).
export const BSS_APPS: readonly BssAppTile[] = [
  {
    id: "murabaha",
    name: "Murabaha",
    href: "/apps/murabaha",
    iconKey: "Scale",
    badge: "PSAK 402",
    badgeTone: "emerald",
    subtitle: "Cost-plus financing, Wakalah/Qabd gate, schedules, Ibra' & Ta'widh",
    standardTag: "PSAK 402 · Fatwa 04/2000 & 111/2017",
  },
  {
    id: "salam",
    name: "Salam",
    href: "/apps/salam",
    iconKey: "Sprout",
    badge: "Batu Agro",
    badgeTone: "emerald",
    subtitle: "100% upfront Ra'sul Mal, Muslam Fih delivery & Parallel Salam",
    standardTag: "PSAK 403 · Fatwa 05/2000",
  },
  {
    id: "deposits",
    name: "Deposits & Teller",
    href: "/apps/deposits",
    iconKey: "Vault",
    badge: "GOLD 1:1",
    badgeTone: "gold",
    subtitle: "Wadiah, Mudharabah, Bullion 1:1 custody & Khazanah dual-custody",
    standardTag: "PSAK 405 · Fatwa 166 & 167/2026",
  },
  {
    id: "parties",
    name: "Parties & Offices",
    href: "/apps/parties",
    iconKey: "Building2",
    badge: "6 Malang",
    badgeTone: "emerald",
    subtitle: "Malang KC/KCP branch tree, CIF/KYC, verified suppliers & BWMP",
    standardTag: "POJK 5/2016 · 4-Eyes",
  },
  {
    id: "procurement",
    name: "Procurement & BAST",
    href: "/apps/procurement",
    iconKey: "Store",
    badge: "Wakalah",
    badgeTone: "emerald",
    subtitle: "Supplier POs, Wakalah 10/2000, BAST goods receipt & bank Qabd",
    standardTag: "Fatwa 10/2000 · 111/2017",
  },
  {
    id: "products",
    name: "Product GL Studio",
    href: "/apps/products",
    iconKey: "Layers",
    badge: "GL Map",
    badgeTone: "emerald",
    subtitle: "Product-to-GL role mappings, PSAK regime locks & override matrix",
    standardTag: "PSAK 401–405 · ISAK 401",
  },
  {
    id: "pools",
    name: "Investment Pools",
    href: "/apps/pools",
    iconKey: "Landmark",
    badge: "Nisbah",
    badgeTone: "emerald",
    subtitle: "Dana Syirkah Temporer (DST) & Net Revenue Sharing distribution",
    standardTag: "Fatwa 15/2000 · PSAK 405",
  },
  {
    id: "accounting",
    name: "Accounting & GL",
    href: "/apps/ledger",
    iconKey: "BookOpen",
    badge: "PSAK 401",
    badgeTone: "emerald",
    subtitle: "70-account COA, Islamic Balance Sheet, journals & Dana Kebajikan",
    standardTag: "PSAK 401 (eks 101)",
  },
  {
    id: "risk",
    name: "Risk & Kolektibilitas",
    href: "/apps/reports?tab=par_aging",
    iconKey: "AlertTriangle",
    badge: "Kol 1–5",
    badgeTone: "red",
    subtitle: "OJK Kolektibilitas 1–5 DPD aging, NPF watchlist, CKPN & PPKA",
    standardTag: "POJK 2/2022 · PSAK 413",
  },
  {
    id: "governance",
    name: "Governance & EOD",
    href: "/apps/governance",
    iconKey: "ShieldCheck",
    badge: "4-Eyes",
    badgeTone: "gold",
    subtitle: "Komite Pembiayaan approvals, COB/EOD WIB runner & GL period locks",
    standardTag: "SE BI 13/23 · POJK 2/2024",
  },
  {
    id: "dps",
    name: "DPS & SKAI Audit",
    href: "/apps/governance?tab=AUDIT",
    iconKey: "FileCheck2",
    badge: "58/58 Pass",
    badgeTone: "emerald",
    subtitle: "DSN-MUI audit guardrails, SHA-256 hash chain & system telemetry",
    standardTag: "POJK 2/2024 · POJK 1/2019",
  },
  {
    id: "reports",
    name: "Reporting & OJK",
    href: "/apps/reports",
    iconKey: "FileSpreadsheet",
    badge: "0 Variance",
    badgeTone: "emerald",
    subtitle: "8-statement PSAK 401 package, PAR analytics & 16-row reconciliation",
    standardTag: "OJK / PAPSI Ready",
  },
] as const;

export interface OjkKolektibilitasInfo {
  readonly kol: 1 | 2 | 3 | 4 | 5;
  readonly label: string;
  readonly ppkaRate: string;
  readonly isNpf: boolean;
  readonly tone: "success" | "warning" | "danger";
}

export function getOjkKolektibilitas(dpd: number): OjkKolektibilitasInfo {
  if (dpd <= 0) {
    return { kol: 1, label: "Kol 1 · Lancar", ppkaRate: "1%", isNpf: false, tone: "success" };
  }
  if (dpd <= 90) {
    return { kol: 2, label: "Kol 2 · DPK", ppkaRate: "5%", isNpf: false, tone: "warning" };
  }
  if (dpd <= 120) {
    return { kol: 3, label: "Kol 3 · Kurang Lancar", ppkaRate: "15%", isNpf: true, tone: "danger" };
  }
  if (dpd <= 180) {
    return { kol: 4, label: "Kol 4 · Diragukan", ppkaRate: "50%", isNpf: true, tone: "danger" };
  }
  return { kol: 5, label: "Kol 5 · Macet", ppkaRate: "100%", isNpf: true, tone: "danger" };
}
