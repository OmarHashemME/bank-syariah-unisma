# برومت الهوية البصرية الكاملة للبنك + الشعار الإسلامي المميّز + واجهة `Odoo-Institutional`

> **الغرض:** برومت جاهز للنسخ والاستخدام في **Gemini Deep Research / Gemini Chat** (لتوسيع الخيارات بالبحث العميق) وفي **Google Stitch** (لتوليد الشعارات والشاشات). يبني فوق أبحاثك الموجودة في `Sources/design/` (`Direction A` + `System 3`) ويعالج **3 ملاحظات حرجة** خرجت من نقاش **Neon + Carbon**.
>
> **ملخص الإصلاحات المدمجة هنا:**
> 1. إصلاح الشعار (`Concept B` لم يظهر فيه حرف `S`، و`Concept A` بلا روح هندسية إسلامية) نحو **3 مسارات إسلامية هندسية نادرة بلا هلال ولا قبة**.
> 2. تحديد خط أنابيب الملفات الرسمي (**`SVG` كأصل رئيسي** + `PDF/X-4`, `EPS`, `ICO`, `PNG`, `WebP`) مع إغلاق خلل الـ JSON الخام داخل `gemini-svg.svg`.
> 3. استعادة بديهية **`Odoo 19/20`** (`<<< | <<< | <<<`، عمق الحجر والورق، `Breadcrumbs`، أزرار الإحصائيات الذكية، وعمود المراجعة `Four-Eyes`) فوق وقار ألوان **`Direction A`**.

---

## انسخ ما بين الخطّين كما هو ⬇️

---

```text
ROLE
You are a Principal Banking Brand Identity Architect, Vector Geometric Type Designer, and
Enterprise Core-Banking UX Director. You have shipped iconic visual identities and daily
high-density operational UIs comparable to DBS, Al Rajhi Bank, Bank Syariah Indonesia (BSI),
Chase, SAP Fiori, and Odoo 19/20 Enterprise.

PROJECT CONTEXT
Brand Name (Latin):  Bank Syariah Simulator (BSS)
Brand Name (Arabic): محاكي البنك الإسلامي
Identity Mission:    An authentic, institutional-grade, multi-jurisdiction Islamic Commercial
                     Bank core platform (ID / MY / SA / BH; supervised by a 14-year former
                     BSI/BSM Branch Manager trained on Temenos T24 and used for real banking
                     operations + university training).
Must NOT look like:  A generic SaaS startup, a crypto wallet, an AI template, or a cliché
                     "green crescent + dome + mosque silhouette" charity banner.

LOCKED BASELINE TOKENS (REUSE — DO NOT DISCARD)
1. Color System ("Direction A: Deep Institutional Authority"):
   - Light Mode: Limestone canvas #F6F5F2 | Card/Sheet #FFFFFF | Table header #EFEDE8 |
                 Subtle hairline #E2DFD7 | Control border #7C786E (WCAG 1.4.11 >= 4.0:1) |
                 Primary Sovereign Marine Navy #102A4C (13.21:1 AAA on canvas) |
                 Accent Burnished Sovereign Bronze #855F26 (5.26:1 AA on canvas) |
                 Ink #171B21 | Secondary #4B5058 | Muted #63686F
   - Dark Mode:  Obsidian-Marine canvas #0E131B | Card #151C27 | Table header #1C2433 |
                 Hairline #2A3446 | Primary #78ACE8 | Accent #D8B26E | Ink #EEF1F5
   - Semantic Accounting Triplets (meaning ONLY, never decorative):
     credit (#0D6843 / #EAF6F0) | debit (#A91E2C / #FDF0F1) | pending (#8A5200 / #FDF5E6) |
     frozen (#4C3575 / #F3EFFA) | info (#154D8A / #EDF4FC) | draft (#4B5058 / #ECEAE4)
   - CRITICAL WCAG 1.4.11 MOAT LAW: Direct Navy #102A4C touching Bronze #855F26 fails
     non-text contrast (2.51:1 Light / 1.19:1 Dark, deltaY = 0.062). ALWAYS separate Navy
     and Bronze shapes with a >=4u–6u negative-space moat on the 48x48 grid!
2. Typography ("System 3: Contemporary Humanist Clarity", 100% Google Fonts / SIL OFL):
   - Latin:     Source Sans 3 (400/500/600/700, tabular-nums 'tnum' 1, lining-nums 'lnum' 1)
   - Arabic:    Noto Sans Arabic (400/500/600/700, optical scale 105%, letter-spacing 0, no synthetic bold)
   - Monospace: Source Code Pro (400/500/600) for GL codes, hashes, IBAN/CIF numbers, audit trails
3. Reference Open-Source Design Benchmarks to Consult:
   - Google Material Design 3 & Material Symbols (optical sizing, grid discipline, accessibility)
   - Google Fonts Noto Arabic/Latin optical pairing
   - Radix UI / WAI-ARIA APG (keyboard navigation, focus rings, semantic state contrast)
   - SAP Fiori Quartz / Horizon (high-density financial table ergonomics)
   - Odoo 19/20 Enterprise (directional Chevron statusbars, Smart Stat Buttons, Control Panels)

=====================================================================
PART 1 — SOLVING THE ICONIC ISLAMIC BANK LOGO (FIXING CONCEPTS A & B)
=====================================================================
Diagnosed Flaws in Previous Iterations:
- Concept B ("Monolith B·S") failed Gestalt figure-ground parity: heavy Navy 'B' dominated
  (32% ink) while 'S' was trapped as a passive 4u negative slit hitting a closed spine,
  so viewers read ONLY 'B' and missed 'S' completely.
- Concept A ("Mizan Vault") achieved crisp geometric balance, yet felt like a generic
  Swiss vault icon lacking unmistakable Islamic architectural/ornamental heritage.

Design 3 NEXT-GENERATION ICONIC CONCEPTS (ZERO crescents, domes, minarets, or clichés!):
All marks MUST sit on a 48x48 even-integer Euclidean grid, use ONLY 2–3 flat geometric
primitives, maintain >=4u–6u moat between contrasting hues, stay razor-sharp at 16px
favicon AND authoritative at 100% K monochrome black emboss on legal PDF contracts, and
obey RTL Non-Mirroring Law (flip [Mark | Wordmark] flex order ONLY — NEVER scaleX(-1)!).

  TRACK 1 — Square Kufic (Banna'i) 1:1 Dual-Glyph Monogram ("B·S" or "م / Mizan")
  - Positive bar width MUST equal negative channel width (e.g., 6u / 6u parity).
  - For "B·S", BOTH terminals of 'S' MUST breach opposite outer edges (top-right &
    bottom-left) so both 'B' and 'S' register instantaneously at first glance!
  - Evaluate whether a pure calligraphic Square Kufic knot reading "BSS" or "م" (Mizan)
    achieves stronger 1-in-1000 institutional recall than Latin letters alone.

  TRACK 2 — Girih / Khatam 8-Point Negative-Space Vault (Chase / Al Rajhi Discipline)
  - A strong architectural octagonal/chamfered Navy mass framing a razor-sharp 8-point
    Islamic Khatam star carved STRICTLY in negative space (with an optional isolated
    Bronze fulcrum core separated by a >=4u moat).
  - Instant Islamic architectural heritage, zero religious clichés, unmistakable silhouette.

  TRACK 3 — Muqarnas Faceted Balance (Mizan) Seal
  - 45-degree Islamic Muqarnas architectural bevel geometry forming a balanced, upward-
    anchored equilibrium emblem (trust, equity, risk-sharing, permanence).

Subtle Islamic Ornamental Grammar (Separate from the Mark!):
- Define a reusable background guilloche / security watermark pattern derived from the
  chosen Girih/Khatam tile at ONLY 2%–3% opacity for:
  * Printed PDF contracts & certificates (anti-tamper bank-note feel!)
  * Sign-in split-panel background & empty states
  * Executive / DPS approval seals
- STRICT BAN: NEVER place ornamental patterns behind financial ledger tables or KPIs.

=====================================================================
PART 2 — HARMONIZED 12+ SUB-APP MODULE ICON SYSTEM
=====================================================================
Design ONE coherent sub-brand icon family on the exact same 48x48 grid, stroke weight,
and chamfer/bevel angle as the winning master logo (1px hairline containers, zero cartoon
gradients) for every module of our 17-schema banking core:
  1. Accounting & Multi-GAAP GL       7. Baitul Maal & Social Finance (Zakat/Waqf)
  2. Cash, Khazanah Vault & CIT       8. Product & Shariah Contract Factory
  3. Party / CIF & KYC Vault          9. IAM, 80 Roles, SoD & Four-Eyes Governance
  4. Funding, Deposits & PDS Pools   10. COB Nightly Batch Engine
  5. Financing (Murabaha/Ijarah/MMQ) 11. Doc Registry WORM & Akad Assembly
  6. Bullion / Gold Banking (GOLD_G) 12. BI Star Schema & Regulatory Reporting

Specify the 2-tier visual rule:
- Navigation/Launcher: Monochrome Navy #102A4C (with Bronze accent ONLY on Bullion GOLD_G
  and Shariah/DPS governance seals, separated by >=4u moat).
- Active State: Inverted subtle Limestone/Navy framing with crisp 2px indicator.

=====================================================================
PART 3 — MASTER SVG & MULTI-TARGET ASSET EXPORT PIPELINE
=====================================================================
Confirm and specify the exact production asset package with SVG as the Single Source of Truth:
- Web & UI (SVG Master):
  * Clean standalone SVGs: logo-light.svg, logo-dark.svg, logo-mono-black.svg,
    logo-mono-white.svg, favicon.svg (with prefers-color-scheme media query).
  * Unified <symbol> sprite for the 12+ module icons + CSS mask-image variants.
  * CRITICAL HYGIENE: ZERO raw unescaped JSON text directly inside <svg> (fix prior
    gemini-svg.svg pitfall! Store tokens inside separate brand-tokens.json or valid XML
    <metadata> only). Outline all <text> wordmarks to <path> for <img> compatibility and
    expand strokes to even-integer filled paths with CCW evenodd winding.
- Legal Print & Embossing:
  * PDF/X-4 (vector, zero font deps) + EPS + CMYK/Pantone spot spec + 100% K seal die.
- OS, PWA & Social:
  * Hinted 16/32px favicon.ico, 180px apple-touch-icon.png, 192/512px PWA PNGs
    (80% maskable safe zone), 1200x630px Open Graph WebP.

=====================================================================
PART 4 — FUSING "DIRECTION A" GRAVITAS WITH "ODOO 19/20" INTUITIVE UX
=====================================================================
CRITICAL UX CORRECTION (DO NOT IGNORE):
Recent flat UI explorations drifted away from Odoo's legendary spatial clarity by making
both canvas and sheet #FFFFFF and replacing directional Chevrons (<<< | <<< | <<<) with
equal-weight flat bars/pills (|||| |||| ||||) where progression and hierarchy vanish!

Enforce ALL 5 Fusion Laws across EVERY desktop screen & Stitch mockup:
1. STONE-AND-PAPER DEPTH:
   - Canvas floor MUST remain warm Limestone #F6F5F2; elevated operational sheets & ledger
     cards sit in crisp White #FFFFFF with 1px #E2DFD7 hairline & sharp 6px architectural
     radius (zero bubbly SaaS pill containers, zero flat white-on-white collapse).
2. DIRECTIONAL CHEVRON PIPELINE (<<< | <<< | <<<):
   - Restore Odoo's sticky 41px .o_form_statusbar using interlocking 27px
     clip-path: polygon() chevrons with 6px miter pointing in reading direction:
     * LTR (EN/ID): left -> right (>>> | >>> | >>>)
     * RTL (AR):    right -> left (<<< | <<< | <<<)
     * Completed:   #EFEDE8 surface / #4B5058 text
     * Current:     #102A4C Navy / #F9FAFB bold text (unmistakable focal anchor!)
     * Future:      #F6F5F2 recessed / #63686F text
   - Show REAL Islamic banking lifecycles (e.g., DRAFT -> DPS_REVIEW -> QABDH_VERIFIED ->
     INAU_4EYES -> POSTED -> MATURED -> CLOSED).
3. HIERARCHICAL CONTROL PANEL (61px) & SMART STAT BUTTONS:
   - Top-left (top-right in RTL): Parent / Child H1 Breadcrumbs (e.g.,
     "Financing / MUR-MLG-2026-00412").
   - Right edge: Rectangular 33px oe_button_box Smart Stat Buttons displaying live counts
     in Source Sans 3 tabular-nums (#102A4C): e.g., [Journal Items: 6], [Qabdh Docs: 3],
     [Schedule: 36], [Ta'zir Charity: 0].
   - Compact 32x27px view switcher: List | Kanban | Pivot | Split.
4. 63% FORM SHEET / 37% (530px) STICKY FORENSIC AUDIT RAIL:
   - Left/Main (63%): 2-column institutional form + 39px <notebook> tabs with crisp 2px
     #102A4C active underline.
   - Right/Rail (37%, max 530px): Sticky Four-Eyes Maker-Checker & SHA-256 Audit Chatter
     Rail (showing Inputter, Checker, DPS Opinion, Timestamp, Hash verification badge).
5. BRONZE RESTRAINT LAW:
   - Restrict #855F26 Burnished Bronze strictly to: (a) 2px topbar institutional rule,
     (b) DPS / Shariah verified seals, (c) GOLD_G bullion custody markers, and
     (d) master logo isolated fulcrum core. Never turn Bronze into generic primary buttons.

=====================================================================
REQUIRED DELIVERABLES (IN ORDER)
=====================================================================
1. Benchmark Comparison Matrix: Evaluate 12 real-world identities (Al Rajhi, SNB, BSI,
   Maybank Islamic, DBS, Chase, HSBC, Swiss private banks, SAP Fiori, Odoo 19/20) on
   Islamic heritage vs restraint, figure-ground legibility at 16px, and workflow clarity.
2. Complete SVG Code Specifications for Tracks 1, 2, and 3 (light, dark, mono-black,
   16px favicon test, and LTR + RTL lockups proving non-mirroring).
3. Master 12-Module Icon Grid Specification + 2–3% opacity Girih PDF watermark SVG tile.
4. Clean-Room brand-tokens.json + CSS Custom Properties covering Light/Dark + Direction A
   + System 3 + Odoo Chevron clip-path geometry.
5. Three Stitch-Ready UI Prompts (copy-paste ready):
   (a) App Launcher Home (12 modules + Limestone/Navy/Bronze poise)
   (b) Murabaha Financing & Akad Contract Workbench (Chevron <<<|<<<|<<<, Smart Stat
       Buttons, 63% Sheet / 37% Four-Eyes Audit Rail, Bilingual PDF Preview tab)
   (c) Dual-Basis GL & Multi-GAAP Trial Balance (tabular-nums, semantic status triplets)
```
