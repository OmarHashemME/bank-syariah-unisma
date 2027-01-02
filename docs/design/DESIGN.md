---
version: "1.0.0"
name: "Bank Syariah Simulator (BSS / محاكي البنك الإسلامي) — Master Design System"
identity: "Direction A (Deep Institutional Authority) · System 3 (Contemporary Humanist Clarity) · Concept A (The Mizan Vault)"
tokens:
  json: "./brand-tokens.json"
  css: "./bss-direction-a.tokens.css"
  lab: "./bss_design_preview_lab.html"
assets:
  logoLight: "../../public/brand/logo-mizan-vault-light.svg"
  logoDark: "../../public/brand/logo-mizan-vault-dark.svg"
  logoReverse: "../../public/brand/logo-mizan-vault-reverse.svg"
  logoMonoBlack: "../../public/brand/logo-mizan-vault-mono-black.svg"
  logoMonoWhite: "../../public/brand/logo-mizan-vault-mono-white.svg"
  favicon: "../../public/brand/favicon.svg"
  modulesSprite: "../../public/brand/modules-sprite.svg"
  girihWatermark: "../../public/brand/girih-watermark.svg"
---

# Bank Syariah Simulator (`BSS` / `محاكي البنك الإسلامي`) — Master Creative & Engineering Design System

> **Institutional Mandate:** Elevate Bank Syariah Simulator from an emerald ERP prototype to a sovereign, audit-grade Islamic commercial core-banking workbench — combining the quiet architectural gravitas of **DBS**, **Al Rajhi**, **JPMorgan Salt**, and **SAP Fiori** with the daily operational velocity and spatial discipline of **Odoo 19 Enterprise**.

---

## 1. Brand Ethos & Visual Craft Philosophy — *"Quiet Institutional Sovereignty"*

Enterprise banking officers, Sharia Supervisory Board (`DPS`) scholars, treasury dealers, and accounting auditors spend **6 to 8 hours a day** reading multi-currency double-entry journals, installment schedules, and four-eyes approval queues. Visual theater is an operational hazard.

Every pixel in BSS obeys five foundational craft laws:

1. **90 / 8 / 2 Chromatic Discipline:**
   - **90% Stone & Paper Neutrals:** Warm Architectural Limestone canvas (`#F6F5F2`, OKLCH chroma `0.0041`) holding Crisp White operational sheets (`#FFFFFF`), divided by `1px` warm stone hairlines (`#E2DFD7`) and architectural `6px` corners. Zero white-on-white flattening; zero heavy drop shadows; zero bubbly SaaS pills.
   - **8% Sovereign Marine Navy (`#102A4C`):** The singular voltage of institutional authority — primary CTAs, active workflow chevrons, table totals, navigation anchors, and the outer vault geometry of the brand mark.
   - **≤ 2% Semantic Signals & Restrained Bronze (`#855F26`):** Color carries accounting or legal meaning, never decoration. Six semantic triplets map `1:1` to PostgreSQL ledger/governance states; Burnished Bronze is legally rationed to four exact institutional touchpoints.
2. **Zero Banking Clichés:** No literal crescents, mosque domes, Greek temple pillars, cartoon scales, glossy multi-stop gradients, neon glows, or floating coin illustrations. Islamic jurisprudence (`Fiqh Muamalat`) is expressed through mathematical equilibrium (*Mizan*), transparent ownership (*Qabdh*), and subtle geometric proportion — never kitsch.
3. **Trilingual Parity (`EN` · `ID` · `AR`):** English, Bahasa Indonesia, and Arabic are first-class operational languages. All spacing, alignment, borders, and directional controls are authored in CSS logical properties (`margin-inline`, `padding-inline`, `border-inline-start`, `text-align: start`) so `dir="rtl"` mirrors layout flow automatically while preserving strict numeral/code LTR isolation and brand-mark invariance.
4. **Immutable Ledger Semantics in the UI:**
   - Account **`262100`** is ALWAYS labeled **`صندوق الأموال الخيرية (Dana Kebajikan)`** across all tables, badges, filters, and printouts. Non-operating late-payment charity (`Ta'zir`) routes exclusively here and is visually segregated from operating profit (`Fatwa DSN-MUI 123/2018`).
   - Asset units (`IDR`, `USD`, `BHD`, `GOLD_G`, `SPEC_UNIT`) are **never** summed into a single total. Footers render asset-segregated totals with explicit unit badges, reserving Burnished Bronze strictly for physical gold custody (`GOLD_G`, `POJK 17/2024`).
5. **Single Source of Truth:** Clean, XML-validated SVGs under `public/brand/`, W3C tokens in `brand-tokens.json`, and drop-in Tailwind v4 / CSS custom properties in `bss-direction-a.tokens.css` govern both live screens and printable `A4` legal *Akad* PDFs.

---

## 2. Master Brand Mark — Concept A: *"The Mizan Vault"*

Standing in the modernist geometric banking lineage of Chermayeff & Geismar's **Chase** octagon (1960) and Anton Stankowski's **Deutsche Bank** frame (1974), **The Mizan Vault** distills double-entry accounting equilibrium (*Mizan*) and sovereign capital stewardship into **three flat geometric primitives**.

### 2.1 Exact Mathematical Construction (`viewBox="0 0 48 48"`)

| Geometric Parameter | Canonical Specification | Analytical Verification |
| :--- | :--- | :--- |
| **Coordinate Grid** | `0 0 48 48` · active bounds `[4..44] × [4..44]` | 100% even integers; pixel-aligned at `24px` and `48px` |
| **Primitives** | 1 compound `<path>` (2 chamfered brackets) + 1 `<rect>` (fulcrum core) | 3 geometric forms; ~231 B inline / ~540 B accessible standalone |
| **Upper-Left Bracket** | `M4 34V10L10 4H34V12H12V34Z` | Wall thickness `8u` (`16.7%` of `H`); `6u` `45°` chamfer; area **`398 u²`** |
| **Lower-Right Bracket** | `M44 14V38L38 44H14V36H36V14Z` | Exact `180°` (`C2`) rotational twin of upper bracket; area **`398 u²`** (Debit = Credit parity) |
| **Fulcrum Core** | `<rect x="18" y="18" width="12" height="12"/>` | Area **`144 u²`**; centered on exact geometric centroid **`(24.00, 24.00)`** |
| **Diagonal Breaches** | Upper-right (`x=34..44, y=4..14`) & lower-left (`x=4..14, y=34..44`) | Articulate transparent, auditable transaction flow through a sealed vault boundary |
| **Ink Coverage** | Primary `34.55%` · Accent `6.25%` · Total `40.80%` | Balanced ink density matching `Source Sans 3` SemiBold/Bold (`600–700`) stems |
| **WCAG 1.4.11 Moat** | **`6.00 u`** cardinal separation (`12..18` and `30..36`) | **`2.00px`** at `16×16px` favicon · **`3.00px`** at `24×24px` · **`6.00px`** at `48×48px` |

#### Why the 6-Unit Moat Is Non-Negotiable (WCAG 1.4.11 Moat Law)
Direct contact between Sovereign Marine Navy (`#102A4C`) and Burnished Bronze (`#855F26`) yields a non-text luminance contrast of only **`2.51:1`** in Light Mode — and their Dark Mode counterparts (`#78ACE8` vs `#D8B26E`) drop to **`1.19:1`** — both failing WCAG 2.2 SC 1.4.11 (`>= 3.0:1`). Surrounding the Bronze fulcrum core with a mandatory **`6.00 u` negative-space moat** (minimum `>= 4.0 u` across all module icons) forces every edge to contrast against the Limestone (`13.21:1` / `5.26:1`), Paper (`14.41:1` / `5.73:1`), or Obsidian (`7.86:1` / `9.32:1`) substrate instead of against each other.

### 2.2 16px Pixel-Hinted Optical Cut (`public/brand/favicon.svg`)
At `16×16px`, one physical pixel equals `3` units of the `48×48` grid. Placing bracket edges at `4, 10, 12, 34, 36, 44` causes fractional anti-aliasing on `1×` displays. Therefore `public/brand/favicon.svg` ships a **dedicated pixel-hinted optical cut** snapping every vertex to a multiple of `3`:
- Brackets: `M3 33V9L9 3H33V12H12V33ZM45 15V39L39 45H15V36H36V15Z` (`3px` wall, `2px` chamfer, exact `/` breach geometry).
- Core: `<rect x="18" y="18" width="12" height="12"/>` (`4×4px` centered), preserving an exact **`2px` (`6u`) moat** on all four sides.
- Embedded `@media (prefers-color-scheme: dark)` swaps fills automatically between `#102A4C / #855F26` and `#78ACE8 / #D8B26E`.

### 2.3 Clear-Space, Minimum Sizes & Trilingual Lockups (`EN` · `ID` · `AR`)

- **Clear-Space Unit (`1x`):** `1x = 12u = 0.25 × Mark Height (H)`.
  - Minimum digital perimeter clear-space: **`1x`** on all four sides.
  - Preferred print / signage clear-space: **`2x`** (`0.50 × H`).
  - Mark-to-wordmark horizontal gap: strictly **`1x`** (`0.25 × H`).
- **Minimum Reproduction Floor:**
  - Standalone mark: **`16×16px`** digital (`favicon.svg`) · **`4 mm`** print.
  - Horizontal lockup: **`120px`** wide digital · **`24 mm`** print. Drop the wordmark below this threshold.
- **Trilingual Lockup Variants:**
  - **English (`EN`, LTR):** `[Mark] — 1x — Bank Syariah Simulator` (`Source Sans 3` `700`, `-0.015em`) + optional compact descriptor `BSS · Core Banking`.
  - **Indonesian (`ID`, LTR):** `[Mark] — 1x — Bank Syariah Simulator` + descriptor `Sistem Perbankan Syariah`.
  - **Arabic (`AR`, RTL):** `[محاكي البنك الإسلامي] — 1x — [Mark]` (`Noto Sans Arabic` `700`, `105%` optical scale, `letter-spacing: 0`, `line-height: 1.38`).
  - **Bilingual Stacked Lockup (Official Masthead / Login / Certificates):** Mark on inline-start (`48px`), primary Latin wordmark stacked above Arabic `محاكي البنك الإسلامي` separated by a `4px` optical baseline gap (or Arabic above Latin in Arabic-primary jurisdictions).
- **RTL Non-Mirroring Logo Law (STRICT):**
  - **NEVER** apply `transform: scaleX(-1)` or horizontally flip the Mizan Vault SVG in `dir="rtl"`. Mirroring reverses the diagonal breaches from `/` to `\`, corrupting trademark geometry.
  - Flip **only** the flex container reading order via natural `dir="rtl"` (`[Mark | Wordmark]` in LTR becomes `[Wordmark | Mark]` visually in RTL, keeping the mark on the leading edge of reading). Enforce `.bss-mark { transform: none !important; }`.

### 2.4 Polarity, Print & Emboss Specifications

| Asset File (`public/brand/`) | Substrate / Use Case | Bracket Ink | Core Ink | Contrast Verified |
| :--- | :--- | :---: | :---: | :--- |
| `logo-mizan-vault-light.svg` | Light UI (`#F6F5F2` / `#FFFFFF`), letterhead | `#102A4C` | `#855F26` | `13.21:1` / `5.26:1` on Limestone |
| `logo-mizan-vault-dark.svg` | Dark UI (`#0E131B` / `#151C27`) | `#78ACE8` | `#D8B26E` | `7.86:1` / `9.32:1` on Obsidian |
| `logo-mizan-vault-reverse.svg` | Navy `#102A4C` Topbar, treasury cards, dark banners | `#FFFFFF` | `#D8B26E` | `14.41:1` / **`7.21:1` AAA** on Navy |
| `logo-mizan-vault-mono-black.svg` | `@media print` A4 *Akad* PDFs, rubber stamps, fax | `#000000` (`100% K`) | `#000000` | `21.00:1` on White (moat preserves separation) |
| `logo-mizan-vault-mono-white.svg` | Single-ink reverse knockout on dark photography | `#FFFFFF` | `#FFFFFF` | `14.41:1` on Navy |
| `favicon.svg` | Browser tab & PWA adaptive icon (`16px` optical cut) | Adaptive | Adaptive | `prefers-color-scheme` aware |

- **Offset Print & Physical Foil:** Navy Bracket ≈ `PMS 2767 C` (`CMYK 100 / 78 / 30 / 45`); Bronze Core ≈ `PMS 7556 C` (`CMYK 20 / 50 / 100 / 30`) or matte satin bronze hot-foil stamp. For blind emboss / deboss on uncoated limestone stock (`350 gsm`), use `logo-mizan-vault-mono-black.svg` with `0.35 mm` bevel relief and no ink fill.

### 2.5 Strict Misuse Rules ("Never Do")

| Violation | Why It Is Forbidden |
| :--- | :--- |
| Closing or shrinking the `6u` moat so Bronze touches Navy | Violates WCAG 1.4.11 (`2.51:1` Light / `1.19:1` Dark) and collapses the mark at `16px`. |
| Applying `scaleX(-1)` in Arabic RTL | Reverses the diagonal breaches (`/` → `\`), breaking trademark invariance. |
| Placing Light Bronze `#855F26` core on Navy `#102A4C` topbar | Fails WCAG 1.4.11 (`2.51:1`); always use `logo-mizan-vault-reverse.svg` (`#FFFFFF` + `#D8B26E`). |
| Rotating `45°` into a diamond, adding drop shadows, bevels, glows, or stroke outlines | Destroys Chase/Deutsche Bank geometric permanence and blurs at micro scale. |
| Embedding raw JSON, scripts, or `<text>` font dependencies inside production SVGs | Breaks strict XML parsers and fails inside `<img>` tags where external web fonts are blocked. |

---

## 3. Color Architecture — Direction A: *"Deep Institutional Authority"*

Grounded in our 30-institution benchmark across global clearing banks, ASEAN/GCC Islamic banks, and enterprise ledger workbenches. All values are locked in [`brand-tokens.json`](./brand-tokens.json) and [`bss-direction-a.tokens.css`](./bss-direction-a.tokens.css).

### 3.1 Core Surface, Border, Brand & Ink Matrix (Light & Dark)

| Role | CSS Variable | Light HEX | Light OKLCH | Dark HEX | Dark OKLCH | Verified Contrast & Usage Law |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **Canvas Floor** | `--bss-canvas` | `#F6F5F2` | `oklch(0.970 0.0041 91.4)` | `#0E131B` | `oklch(0.186 0.0182 259.7)` | Global workspace stone floor; eliminates pure-white/black glare over 8h shifts |
| **Operational Sheet** | `--bss-sheet` | `#FFFFFF` | `oklch(1.000 0.0000 0.0)` | `#151C27` | `oklch(0.225 0.0240 259.3)` | Form sheets, KPI cards, ledger tables, modals (`ΔL +0.039` Dark) |
| **Table Header / Alt** | `--bss-sheet-alt` | `#EFEDE8` | `oklch(0.946 0.0070 88.6)` | `#1C2433` | `oklch(0.260 0.0306 262.7)` | `<thead>`, completed chevrons, sticky summary footers, rail headers |
| **Sunken Well** | `--bss-sunken` | `#F6F5F2` | `oklch(0.970 0.0041 91.4)` | `#11171F` | `oklch(0.203 0.0200 259.5)` | Upcoming chevrons, read-only input wells |
| **Row Hover Wash** | `--bss-hover` | `#F7F5F0` | `oklch(0.970 0.0070 88.6)` | `#202A3B` | `oklch(0.284 0.0345 260.8)` | Interactive table row & stat button hover (predefined token — see OKLCH rule) |
| **Selected Row** | `--bss-selected` | `#E9EEF5` | `oklch(0.948 0.0140 252.0)` | `#1B2A40` | `oklch(0.282 0.0420 254.0)` | Subtle Marine-tinted active selection in list/split views |
| **Hairline Divider** | `--bss-hairline` | `#E2DFD7` | `oklch(0.904 0.0113 89.7)` | `#2A3446` | `oklch(0.324 0.0350 262.0)` | Decorative `1px` sheet frames, row separators, section rules |
| **Control Border** | `--bss-control` | `#7C786E` | `oklch(0.573 0.0158 88.7)` | `#6D7C94` | `oklch(0.583 0.0411 259.8)` | **WCAG 1.4.11:** `4.40:1` Light / `4.04:1` Dark on Sheet (supersedes blueprint `#4A5870` which failed at `2.38:1`!) |
| **Primary Navy** | `--bss-primary` | `#102A4C` | `oklch(0.285 0.0703 256.2)` | `#78ACE8` | `oklch(0.732 0.1037 252.7)` | `13.21:1` AAA Light / `7.86:1` AAA Dark; primary CTA, active chevron, links |
| **Primary Hover** | `--bss-primary-hover` | `#0B1F3A` | `oklch(0.239 0.0581 256.7)` | `#94BEF0` | `oklch(0.790 0.0846 253.2)` | Deterministic darken (Light) / lift (Dark) |
| **Primary Active** | `--bss-primary-active` | `#081629` | `oklch(0.195 0.0480 257.0)` | `#A9CBF2` | `oklch(0.835 0.0680 253.0)` | Pressed state for primary actions |
| **On-Primary Ink** | `--bss-on-primary` | `#F9FAFB` | `oklch(0.985 0.0017 247.8)` | `#0C1522` | `oklch(0.194 0.0297 257.5)` | `13.79:1` AAA Light / `7.74:1` AAA Dark text directly inside primary fill |
| **Focus Ring** | `--bss-focus` | `#1E4E8C` | `oklch(0.426 0.1151 256.3)` | `#8EC0F5` | `oklch(0.792 0.0924 250.5)` | `8.32:1` Light / `8.97:1` Dark; `2px solid` `:focus-visible`, `2px` offset |
| **Burnished Bronze** | `--bss-accent` | `#855F26` | `oklch(0.514 0.0881 74.3)` | `#D8B26E` | `oklch(0.783 0.0970 81.1)` | `5.26:1` AA Light / `8.57:1` AAA Dark — **STRICTLY RESTRICTED** (see §3.3) |
| **Bronze Soft Fill** | `--bss-accent-soft` | `#F5EFE4` | `oklch(0.954 0.0160 82.8)` | `#2A2419` | `oklch(0.264 0.0213 82.5)` | `5.01:1` Light / `7.70:1` Dark strictly for DPS seal & `GOLD_G` containers |
| **Primary Ink** | `--bss-ink` | `#171B21` | `oklch(0.221 0.0132 258.4)` | `#EEF1F5` | `oklch(0.957 0.0063 255.5)` | `17.28:1` AAA Light / `15.10:1` AAA Dark; monetary values & headings |
| **Secondary Ink** | `--bss-ink-2` | `#4B5058` | `oklch(0.432 0.0120 258.0)` | `#B5BFCE` | `oklch(0.802 0.0200 256.0)` | `8.12:1` AAA Light / `9.21:1` AAA Dark; labels, table headers, audit summaries |
| **Muted Ink** | `--bss-ink-3` | `#63686F` | `oklch(0.518 0.0110 258.0)` | `#8C98AB` | `oklch(0.674 0.0250 256.0)` | `5.61:1` AA Light / `5.86:1` AA Dark; timestamps, future chevrons, hints |
| **Global Topbar** | `--bss-topbar` | `#102A4C` | — | `#0A0F16` | — | `46px` persistent institutional chrome crowned by `2px` `--bss-topbar-rule` |

> **Color-Space Engineering Warning:** Never synthesize hover or neutral washes with `color-mix(in oklch, ...)` on low-chroma stone (`C ≤ 0.01`) or obsidian surfaces — browsers suffer polar hue-interpolation jumps near the achromatic axis. Always reference predefined hex tokens (`--bss-hover`, `--bss-sheet-alt`) or interpolate `in oklab` / `in srgb`.

### 3.2 Elevation Ladder & Interactive State Architecture

BSS builds spatial depth through **tonal stepping + `1px` crisp hairlines** first, shadows second:

| Layer | Light Surface + Border | Dark Surface + Border | Shadow Token | Typical Elements |
| :--- | :--- | :--- | :--- | :--- |
| **L0 · Canvas** | `#F6F5F2` (none) | `#0E131B` (none) | None | Page shell, statusbar tray |
| **L1 · Sheet** | `#FFFFFF` + `1px #E2DFD7` | `#151C27` + `1px #2A3446` | `--bss-shadow-sheet` (`0 1px 2px rgb(23 27 33 / .04)`) | `DocumentSheet`, `OdooDataTable`, `ForensicAuditRail`, Launcher tiles |
| **L2 · Raised** | `#FFFFFF` + `1px #7C786E` | `#1C2433` + `1px #6D7C94` | `--bss-shadow-raised` (`0 4px 12px rgb(23 27 33 / .08)`) | Dropdown menus, tooltips, user/actor switcher |
| **L3 · Overlay** | `#FFFFFF` + `1px #E2DFD7` | `#151C27` + `1px #2A3446` | `--bss-shadow-overlay` (`0 16px 40px rgb(23 27 33 / .16)`) | `CommandPalette` (`Ctrl+K`), `CoreInspectorDrawer`, `BssProfileModal` |

**Interactive States Contract:**
- **Primary Button:** `--bss-primary` → Hover `--bss-primary-hover` → Active `--bss-primary-active` → Disabled `opacity: 0.45; cursor: not-allowed` → Focus `2px solid var(--bss-focus)` with `2px` offset.
- **Secondary / Control Button & Input:** `--bss-sheet` with `1px solid var(--bss-control)` → Hover `--bss-hover` → Focus `border-color: var(--bss-focus)` + `outline: 2px solid var(--bss-focus)`.
- **Data Table Row:** `--bss-sheet` → Hover `--bss-hover` → Selected `--bss-selected` with `2px` inline-start `--bss-primary` bar.

### 3.3 The Bronze Restraint Law (`#855F26` / `#D8B26E`)

Burnished Bronze is a **sovereign institutional seal**, not a generic accent. It is permitted in **strictly four places** across the entire application:
1. **Institutional Chrome Rule:** The `2px` bottom rule along the `46px` `GlobalNavBar` (`.o_main_navbar`) — rendered in reverse-polarity satin bronze **`#D8B26E`** directly against the `#102A4C` Navy topbar (`7.21:1` AAA, avoiding the `2.51:1` `#855F26`-on-Navy Moat Law violation and harmonizing directly with `logo-mizan-vault-reverse.svg`).
2. **Sharia Attestation Seals:** `DPS` (*Dewan Pengawas Syariah*) opinion stamps, verified fatwa badges, and the `WS-03` Governance shield core.
3. **Physical Gold Custody (`GOLD_G`):** Bullion workspace (`WS-13`), gold-gram ledger columns, and `AssetUnitBadge` for `GOLD_G` (`POJK 17/2024` ring-fencing so officers never confuse `scale-6` gold grams with fiat currency).
4. **Master Brand Mark Core:** The isolated `12×12` fulcrum square inside Concept A (always across its `6u` negative-space moat).

*Never use Bronze for ordinary primary CTAs, chart fills, generic alert banners, or decorative card headers.*

### 3.4 Six Semantic Accounting Triplets (Meaning Only — `1:1` PostgreSQL Mapping)

Every domain status in PostgreSQL maps cleanly to one of six semantic triplets. Legacy emerald/slate `BadgeTone` values (`src/components/odoo-kit/types.ts`) must migrate to these six exact keys:

| Semantic Tone | Light (`fg` / `bg` / `border`) | Light CR | Dark (`fg` / `bg` / `border`) | Dark CR | PostgreSQL & Sharia Accounting Scope |
| :--- | :--- | :---: | :--- | :---: | :--- |
| **`credit`** | `#0D6843` / `#EAF6F0` / `#A6D8BF` | `6.15:1` | `#5CD19E` / `#102B21` / `#1F5943` | `7.97:1` | `POSTED`, `ACTIVE`, `VERIFIED`, `SUCCEEDED`, `SETTLED`, `CURED`, `ZERO_VARIANCE`, `CREDIT` |
| **`debit`** | `#A91E2C` / `#FDF0F1` / `#E9B5BA` | `6.50:1` | `#F07B85` / `#32161B` / `#692B34` | `6.22:1` | `REJECTED`, `OVERDUE`, `SHORTFALL_OPEN`, `BREACHED`, `VARIANCE`, `DEBIT`, `Ta'zir` warning |
| **`pending`** | `#8A5200` / `#FDF5E6` / `#E8CA8C` | `5.89:1` | `#E8B55D` / `#2E2311` / `#634A22` | `8.21:1` | `INAU`, `INAU_4EYES`, `AWAITING_APPROVAL`, `PENDING_DPS`, `HARDSHIP_REVIEW`, `IN_TRANSIT`, `PENDING_RETURN` |
| **`frozen`** | `#4C3575` / `#F3EFFA` / `#C9BBE6` | `8.94:1` | `#B99EF0` / `#221B33` / `#4A3A70` | `7.24:1` | `LEGAL_HOLD`, `PPATK_FREEZE`, `COURT_ORDER`, `BLOCK_ALL`, `ON_BLOCK_LEAVE` (*Cuti Wajib*), `QUARANTINED_DLQ` |
| **`info`** | `#154D8A` / `#EDF4FC` / `#B5D0EE` | `7.70:1` | `#7EB8F5` / `#12243A` / `#254A75` | `7.51:1` | `DPS_REVIEW`, `QABDH_VERIFIED`, `OFF_BS_ADMIN`, `IN_PROGRESS`, `SYNDICATED`, `PLT_ACTING` |
| **`draft`** | `#4B5058` / `#ECEAE4` / `#CFCBC1` | `6.75:1` | `#B5BFCE` / `#222B3B` / `#3A475E` | `7.66:1` | `DRAFT`, `SUBMITTED`, `CLOSED`, `ARCHIVED`, `REVERSED`, `VOIDED` |

> **Special GL Badge Rule (`262100`):** Whenever Account `262100` (`صندوق الأموال الخيرية (Dana Kebajikan)`) appears as a Ta'zir charity sink or social-finance ledger target, render it with the **`info`** or **`credit`** ring-fenced social indicator paired with its verbatim code `262100` in `Source Code Pro` — never mixed with operating margin rows.

---

## 4. Typography — System 3: *"Contemporary Humanist Clarity"*

100% open-source (`SIL OFL-1.1`, zero enterprise licensing exposure). Designed for 8-hour desktop readability by pairing Adobe's **binary metric twins** (`Source Sans 3` and `Source Code Pro`, sharing an exact **`0.486` x-height** and **`0.660` cap-height** for seamless `1.00em` inline parity) with **`Noto Sans Arabic`**.

### 4.1 Typeface Roster & `next/font/google` Wiring

| Slot | Font Family | Weights | Key Optical & OpenType Rules |
| :--- | :--- | :---: | :--- |
| **Latin UI & Display (`en`, `id`)** | `Source Sans 3` | `400, 500, 600, 700` | Open humanist apertures, double-storey `a`/`g`; mandatory `"tnum" 1, "lnum" 1` on every number; `+0.5–1px` lift (`15px` body / `14.5px` table) compensates for `0.486` x-height |
| **Arabic Companion (`ar`)** | `Noto Sans Arabic` | `400, 500, 600, 700` | **`105%` optical scale** (`size-adjust: 105%` or `15.75px` body); **`letter-spacing: 0 !important`**; **`font-synthesis: none`**; explicit leading `1.70` body / `1.62` table / `1.38` headings; wrap embedded Arabic phrases inside LTR clauses (and Latin parentheticals inside RTL clauses) in **`<bdi class="bss-bdi">`** (`unicode-bidi: isolate`) so parentheses never invert |
| **Identifiers & Ledger Codes** | `Source Code Pro` | `400, 500, 600` | Exact `0.486` x-height twin; `"zero" 1` (slashed zero), serifed `1`, tailed `l`; strictly for GL codes (`262100`), CIF, IBAN, NIK, contract refs, SHA-256 hashes; always `direction: ltr; unicode-bidi: isolate` |
| **Low-Vision Accessibility Option** | `Atkinson Hyperlegible Next` + `Mono` | `400, 500, 600, 700` | Optional user-preference profile for maximum `1 / I / l / 0 / O` disambiguation |

```tsx
// src/app/layout.tsx — System 3 Font Configuration
import { Source_Sans_3, Noto_Sans_Arabic, Source_Code_Pro } from "next/font/google";

const sourceSans = Source_Sans_3({
  subsets: ["latin"], weight: ["400", "500", "600", "700"],
  variable: "--font-source-sans", display: "swap",
});
const notoArabic = Noto_Sans_Arabic({
  subsets: ["arabic"], weight: ["400", "500", "600", "700"],
  variable: "--font-noto-arabic", display: "swap",
});
const sourceCode = Source_Code_Pro({
  subsets: ["latin"], weight: ["400", "500", "600"],
  variable: "--font-source-code", display: "swap",
});
```

### 4.2 Desktop Banking Workbench Type Scale & Density Spec

| Role Token | Latin Size (`Source Sans 3`) | Arabic Size (`105%`) | Weight | Leading (`EN/ID` · `AR`) | Tracking (`EN/ID` · `AR`) | OpenType & Application |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `hero-balance` | `34px` (`clamp(2.125rem, 1.6rem + 1.5vw, 2.875rem)`) | `36px` | `600` | `1.10` · `1.28` | `-0.02em` · `0` | `tnum lnum` — Vault totals, net financing book |
| `page-title` (`H1`) | `20px` (Breadcrumb H1) / `28px` (Cockpit) | `21px` / `29.4px` | `600` | `1.30` · `1.38` | `-0.01em` · `0` | `tnum lnum` — Control Panel breadcrumb H1 |
| `section-heading` (`H2`) | `16px` | `16.8px` | `600` | `1.38` · `1.48` | `-0.005em` · `0` | Sheet section titles, modal headers |
| `card-title` (`H3`) | `14px` | `14.7px` | `600` | `1.36` · `1.50` | `0` · `0` | KPI cards, Audit Rail header, launcher titles |
| `body-default` | `15px` (`0.9375rem`) | `15.75px` | `400` | `1.55` · `1.70` | `0` · `0` | Prose, compliance notes, Akad clauses |
| `table-cell` / `ledger` | `14.5px` (Standard) · `13.5px` (Dense GL) | `15.2px` · `14.2px` | `400` / `500` | `1.42` · `1.62` | `0` · `0` | `tnum lnum` — Journal lines, schedules, amounts |
| `table-header` / `label` | `12.5px` (`0.78125rem`) | `13.1px` | `600` | `1.32` · `1.50` | `0.025em` · `0` | `<thead>`, form `<label>`, smart stat labels (strip `uppercase` in Arabic!) |
| `micro-meta` / `badge` | `11.5px` | `12.1px` | `600` | `1.32` · `1.45` | `0.03em` · `0` | Status badges, chevrons, timestamps (`0` tracking in AR) |
| `mono-code` | `13.5px` (`Source Code Pro`) | `13.5px` (`ltr`) | `500` | `1.38` · `1.38` | `0` · `0` | `tnum lnum zero` — GL `262100`, `MUR-MLG-2026-00412`, `SHA-256` |

**Workbench Density Modes:**
- **Standard Institutional Desk (`default`):** `40px` table rows, `32px` inputs, `24px` sheet padding, `14.5px` cells — optimal for Murabaha contracts, KYC, and DPS approvals.
- **High-Density Ledger (`data-density="compact"`):** `36px` table rows, `28px` inputs, `16px` sheet padding, `13.5px` cells — optimal for Trial Balance (`WS-02`), COB Batch logs (`WS-03`), and Multi-GAAP BI (`WS-16`).

**Arabic RTL Typographic Non-Negotiables:**
1. **Never** apply `letter-spacing > 0` or `text-transform: uppercase` to Arabic strings — positive tracking shatters cursive Kashida/glyph ligatures.
2. **Always** load static or variable weights (`400/500/600/700`) and enforce `font-synthesis: none` so browsers never smear synthetic bold/oblique strokes across cursive joins.
3. **Always** isolate monetary columns, GL codes, IBANs, and hashes with `dir="ltr"` and `unicode-bidi: isolate` inside RTL tables so `-125,000,000` and `MUR-MLG-2026-00412` never reverse hyphens or digits.

---

## 5. Harmonized 16-Workspace Identity & Icon Grammar (`public/brand/modules-sprite.svg`)

The original 12-module icon sprite (`Sources/design/12_app_module_logos_vector_svg_sprite.svg`) has been **unified, audited, and seamlessly expanded to all 16 institutional workspaces** (`WS-01`–`WS-16`) defined in `BSS_MASTER_BLUEPRINT_NEXTJS_AND_DB.md` (covering `278 / 278` PostgreSQL tables across 18 schemas).

### 5.1 Shared Geometric Icon Grammar
Every icon inside `public/brand/modules-sprite.svg` inherits the exact DNA of **The Mizan Vault**:
- **`48×48` even-integer `viewBox`** · `6–8u` primary wall weight · crisp `45°` architectural chamfers · `2–3` flat geometric primitives.
- **WCAG 1.4.11 Moat Compliance:** Every pair of colored shapes inside every symbol is separated by **`>= 4u` negative space** (`6u` in `WS-03` Governance shield, `8u` in `WS-13` Bullion ingot).
- **Theme-Reactive CSS Custom Properties:** Instead of hardcoded hexes, symbols bind to `--bss-ico-primary`, `--bss-ico-info`, `--bss-ico-credit`, `--bss-ico-debit`, `--bss-ico-frozen`, and `--bss-ico-bronze`. One single sprite file adapts cleanly to Light Mode, Dark Mode, and `100% K` Print Mode.
- **Bronze Restraint Applied to Launcher Icons:** The legacy 12-icon sprite used Bronze on 8 of 12 icons (diluting its prestige). Our harmonized 16-icon sprite enforces the Bronze Restraint Law strictly — **only `WS-03` (DPS seal inside Governance shield) and `WS-13` (Bullion `GOLD_G` ingot) carry `--bss-ico-bronze`**.

### 5.2 Complete 16-Workspace Registry & Directional Lifecycles

| ID | Route | Workspace (`EN` · `ID` · `AR`) | Sprite Symbol ID | Geometric Metaphor & Ink Roles | Chevron Lifecycle (`LTR` · flips `<<<` in `AR`) |
| :-: | :--- | :--- | :--- | :--- | :--- |
| **`WS-01`** | `/apps/core-control` | **Core Control Center**<br>Pusat Kendali Inti · مركز التحكم والعمليات | `#ws-01-core-control` | Chamfered console frame (Navy) + business-date clock hands (Info) | `OPEN → COB_RUNNING → BALANCING → VERIFIED → ROLLED_OVER` |
| **`WS-02`** | `/apps/ledger` | **Accounting & Multi-GAAP GL**<br>Akuntansi & Buku Besar Multi-GAAP · المحاسبة ودفتر الأستاذ | `#ws-02-ledger` | Balanced T-account Debit page (Navy) & Credit page (Credit) | `INAU → POSTED → RECONCILED → CLOSED → REVERSED` |
| **`WS-03`** | `/apps/governance` | **Governance, IAM & COB Ops**<br>Tata Kelola, IAM & Tutup Hari · الحوكمة والصلاحيات وإغلاق اليوم | `#ws-03-governance` | Chamfered shield (Navy) + isolated DPS seal core (**Bronze**, `6u` moat) | `SUBMITTED → 4EYES_INAU → DPS_REVIEW → APPROVED → EXECUTED` |
| **`WS-04`** | `/apps/products` | **Product & Contract Factory**<br>Pabrik Produk & Akad Syariah · مصنع المنتجات والعقود الشرعية | `#ws-04-products` | Layered template bars (Info/Navy) + GL-mapped confirmation tile (Credit) | `DRAFT → DPS_FATWA → GL_MAPPED → APPROVED → ACTIVE → RETIRED` |
| **`WS-05`** | `/apps/parties` | **Parties, CIF & KYC Vault**<br>Nasabah, CIF & Brankas KYC · العملاء والملف الموحد CIF | `#ws-05-parties` | Chamfered institutional identity bust (Info head, Navy shoulders, `6u` moat) | `PROSPECT → KYC_PENDING → EDD_REVIEW → ACTIVE → FROZEN` |
| **`WS-06`** | `/apps/procurement` | **Procurement, Trade & Qabdh**<br>Pengadaan, Aset & Qabdh · المشتريات والقبض الشرعي | `#ws-06-procurement` | Physical warehouse canopy (Navy) + verified possessed asset crate (Credit) | `REQUISITION → PO_ISSUED → GOODS_RECEIVED → QABDH_VERIFIED → HANDED_OVER` |
| **`WS-07`** | `/apps/cash-teller` | **Cash, Khazanah Vault & CIT**<br>Khazanah, Teller & CIT · الخزينة والصرافين ونقل النقد | `#ws-07-cash-teller` | Currency treasury frame (Navy) + centered denomination seal (Credit) | `SHIFT_OPEN → OPERATING → COUNTING → VARIANCE_REVIEW → CLOSED` |
| **`WS-08`** | `/apps/deposits` | **Deposits, Wadiah & Term Funds**<br>Simpanan, Wadiah & Deposito · الودائع والادخار وحسابات الاستثمار | `#ws-08-deposits` | Deposit inflow arrow (Credit) settling into safekeeping vault tray (Navy) | `PENDING → ACTIVE → HOLD_LOCKED → MATURED → CLOSED` |
| **`WS-09`** | `/apps/contracts` | **Origination & Islamic Financing**<br>Origination & Pembiayaan Syariah · طلب التمويل والعقود الإسلامية | `#ws-09-contracts` | Architectural balance beam (Navy) flanking Cost pan (Info) & Margin pan (Credit) | `DRAFT → UNDERWRITING → DPS_CHECK → QABDH_OK → AKAD_SIGNED → ACTIVE → SETTLED` |
| **`WS-10`** | `/apps/collateral` | **Collateral, Rahn & Shortfalls**<br>Agunan, Rahn & Eksekusi · الضمانات والرهن وتصفية الفائض | `#ws-10-collateral` | Pledge shackle (Frozen violet) over keyed security block (Navy, `4u` moat) | `PLEDGED → APPRAISED → ACTIVE → SHORTFALL_OPEN → LIQUIDATED → SURPLUS_RETURNED` |
| **`WS-11`** | `/apps/collections` | **Delinquency, ECL & Collections**<br>Kolektibilitas, CKPN & Penagihan · التعثر والمخصصات والتحصيل | `#ws-11-collections` | Precision risk delta (Debit crimson) framing exposure bar (Navy) | `OPEN → CONTACTED → PTP_ACTIVE → HARDSHIP_REVIEW → LEGAL_LIQUIDATION → CURED` |
| **`WS-12`** | `/apps/pools-treasury` | **Investment Pools & Treasury**<br>Pool Investasi, Treasury & Sukuk · محافظ الاستثمار والخزينة والصكوك | `#ws-12-pools-treasury` | Octagonal Mudarabah pool ring (Navy) + distributed profit diamond (Credit) | `POOL_OPEN → ACCRUING → PER_IRR_CALC → PROFIT_DISTRIBUTED → SETTLED` |
| **`WS-13`** | `/apps/bullion` | **Bullion & Gold Banking (`GOLD_G`)**<br>Bullion & Bank Emas · المصرفية الذهبية والسبائك | `#ws-13-bullion` | Chamfered gold ingot (**Bronze**) floating `8u` above vault shelf (Navy) | `ASSAYED → VAULTED → ALLOCATED → CUSTODY_BILLED → DELIVERED` |
| **`WS-14`** | `/apps/social-finance` | **Baitul Maal & Social Finance**<br>Baitul Maal & Keuangan Sosial · بيت المال والتمويل الاجتماعي | `#ws-14-social-finance` | Protective sanctuary canopy (Navy) sheltering 3 Asnaf/Dana Kebajikan pillars (Credit) | `COLLECTED → VERIFIED → ALLOCATED_ASNAF → DISBURSED → IMPACT_MEASURED` |
| **`WS-15`** | `/apps/rules-studio` | **Decision Rules & Policy Studio**<br>Studio Aturan Keputusan · استوديو قواعد القرار والسياسات | `#ws-15-rules-studio` | Root/leaf policy nodes (Navy) connected by deterministic DAG bus (Info) | `DRAFT → DAG_VALIDATED → DPS_FATWA → PUBLISHED → SUPERSEDED → RETIRED` |
| **`WS-16`** | `/apps/reports-bi` | **BI Analytics & Multi-GAAP Reports**<br>BI & Laporan Multi-GAAP · التحليلات والتقارير التنظيمية | `#ws-16-reports-bi` | Three ascending governed statement columns (Navy · Info · Credit) | `DRAFT_QUERY → SQL_CHECKED → 4EYES_PUBLISHED → EXECUTED → AUDITED` |

### 5.3 App Launcher Tile Spec (Upgrading `AppLauncherGrid.tsx`)
- Replace legacy colorful multi-stop gradients (`APP_ICON_GRADIENT`) and the dark-emerald hero banner with a **Stone-and-Paper Executive Cockpit**:
  - Top Executive Strip: Crisp White sheet (`#FFFFFF`) with `1px #E2DFD7`, left `3px` Sovereign Marine Navy accent bar, active Jurisdiction/Branch badge, Business Date (`tabular-nums`), and 4 live KPI blocks (`Net Assets`, `Khazanah Vault`, `GOLD_G` Bronze-marked custody, `4-Eyes Pending`).
  - **16 Workspace Tiles:** `4`-column responsive grid (`grid-template-columns: repeat(auto-fill, minmax(210px, 1fr))`), `6px` radius, `1px #E2DFD7` border, `#FFFFFF` sheet surface, containing a `56×56px` `#F6F5F2` inset icon well housing the `48×48px` sprite symbol (`<use href="/brand/modules-sprite.svg#ws-XX-..."/>`), trilingual title, regulatory tag (`PSAK 402 · Fatwa 04/2000`), and live tabular badge counter.
  - Hover micro-interaction: `border-color` shifts to `--bss-primary` (`140ms`), subtle `translateY(-1px)` lift, zero glow or scale bounce.

---

## 6. Redesigned Odoo-Institutional Component System (`src/components/odoo-kit/*`)

Every existing component in `src/components/odoo-kit/` is preserved structurally and upgraded from legacy Highland Emerald (`#0F4C3A`) to **Direction A + System 3 + RTL parity**.

### 6.1 Direct Component Migration Map

| Existing File | Legacy State (Retire) | Upgraded Direction A Institutional Spec |
| :--- | :--- | :--- |
| **`GlobalNavBar.tsx`** | `bg-[#0F4C3A]`, `border-[#0A382A]`, plain text brand name | `.o_main_navbar` (`46px` sticky): `#102A4C` Navy (`#0A0F16` Dark) + **`2px` bottom Burnished Bronze rule** (`--bss-topbar-rule`). Embed `logo-mizan-vault-reverse.svg` (`24×24px`, unflipped in RTL) beside wordmark. Add Language (`EN/ID/AR`) and Theme (`Light/Dark`) toggles in systray alongside Jurisdiction Clock (`WIB/MYT/AST`) and `Ctrl+K` trigger. |
| **`ControlPanel.tsx`** | `min-h-[56px]`, `#0F4C3A` buttons, `rounded-full` search pill, `list\|kanban\|form` only | `.o_control_panel` (`min-h-[61px]`, sticky `top: 46px`): Start = `Parent / Child` **H1 Breadcrumb** (`20px` `600`, parent link in `--bss-primary`, chevron flips automatically in RTL). Center = crisp `4px`-radius search bar (`border: 1px solid var(--bss-control)`) with removable semantic facets. End = **`oe_button_box` Smart Stat Buttons** (`33px` height, live `tabular-nums` Navy counts) + `32×27px` **4-mode View Switcher** (`List \| Kanban \| Pivot \| Split`) + `4px`-radius `--bss-primary` CTA (`+ New`). |
| **`StatusBarChevron.tsx`** | Hardcoded `#0f4c3a` / `#e6f0ec` / `#e7ebed`, LTR-only polygon | `.o_form_statusbar` (`min-h-[41px]`, sticky `top: 107px`, `--bss-canvas` floor). Uses `data-state="completed\|active\|upcoming\|danger"` on `27px` interlocking `.odoo-chevron` items (`-5px` inline-start interlock, `9px` miter tip): Completed `#EFEDE8 / #4B5058`, Active `#102A4C / #F9FAFB` bold, Upcoming `#F6F5F2 / #63686F` + `1px` inset hairline. **In `[dir="rtl"]`, polygon vertices flip automatically (`>>>` ↔ `<<<`).** |
| **`DocumentSheet.tsx`** | `63% / 37%` uncapped rail, `rounded-lg`, hardcoded `#dee2e6` / `#0f4c3a`, `text-right` on `<dd>` | `.o_form_split` (`minmax(0, 1fr) minmax(0, min(37%, 530px))`; collapses cleanly `< 1100px`). `.o_form_sheet` (`#FFFFFF`, `1px #E2DFD7`, **`6px` radius**, `24px` padding). 2-column `<dl>` metadata with logical `text-end` and `dir="ltr"` on numeric/code values. **`39px` `<notebook>` tabs** with crisp `2px --bss-primary` active underline and subtle `140ms` ink transition. |
| **`ForensicAuditRail.tsx`** | Static (non-sticky), emerald `#0f4c3a`, single `actorId` field | `.o_audit_rail` (**sticky** `top: 156px`, `max-width: 530px`, `6px` radius). Displays structured **Four-Eyes Verification Cards**: Maker (`Inputter`), Checker (`Authorizer`), `DPS_SC_MEM` Sharia Sign-off seal (Bronze accent strip when attested), UTC timestamp + Bank Business Date, and truncated `SHA-256` hash chain badge with one-click copy. Uses `.bss-empty` Girih watermark when empty. |
| **`OdooDataTable.tsx`** | `#f8f9fa` thead, `#e7ebed` tfoot, `#e6f0ec` selection, `text-left`/`text-right`, `rounded-lg` | `6px` radius, `1px #E2DFD7`, sticky `40px` (`36px` compact) `thead` in **`#EFEDE8`**, `1px` row hairlines, `#F7F5F0` hover, `#E9EEF5` selection with `2px` inline-start Navy indicator. Logical `text-start` / `text-end`; numeric columns carry `dir="ltr"` + `Source Sans 3` `tnum lnum`; code columns carry `.bss-code` (`Source Code Pro` + slashed zero). Sticky `37.5px` `tfoot` enforces **Asset-Segregated Totals** (`IDR`, `USD`, `GOLD_G` in Burnished Bronze). |
| **`StatusBadge.tsx` & `types.ts`** | Legacy 6 tones (`info/warning/success/neutral/danger/muted_reversal`) with emerald/slate hexes, `rounded-full` | Migrate `BadgeTone` to the 6 canonical accounting triplets (`credit \| debit \| pending \| frozen \| info \| draft`) using `.bss-badge[data-tone="..."]` (`3px` architectural chip radius, `20px` height, `1px` border). `AssetUnitBadge` uses `--bss-accent` + `--bss-accent-soft` strictly for `GOLD_G`. |
| **`CommandPalette.tsx`** | Lists 12 legacy apps, `rounded-lg` emerald accents | Expand registry to all **16 Workspaces (`WS-01`–`WS-16`)** with inline sprite symbols, quick actions (Switch Role, Toggle Theme, Switch `EN/ID/AR`, Jump to Account `262100`), keyboard hints (`↑↓`, `Enter`, `Esc`), and `L3` overlay elevation. |

### 6.2 Keyboard Ergonomics & Shortcuts (Power-Operator Standard)

| Shortcut | Scope | Deterministic Action |
| :--- | :--- | :--- |
| `Ctrl + K` / `⌘ + K` | Global | Open / focus `CommandPalette` across all 16 workspaces & commands |
| `Alt + H` | Global | Return to 16-Workspace Executive Cockpit (`/`) |
| `Alt + N` | Workspace List / Form | Trigger Control Panel Primary Action (`+ New Record / Journal`) |
| `Alt + S` | Form Sheet | Save draft / stage command into Four-Eyes `INAU` queue |
| `Alt + Shift + D` | Global | Toggle Light (Warm Limestone) ↔ Dark (Obsidian-Marine) |
| `Alt + Shift + L` | Global | Cycle operational locale `EN → ID → AR (RTL)` |
| `J` / `K` + `Enter` | `OdooDataTable` | Move row selection down / up and open focused record |
| `←` / `→` | `<notebook>` & Audit `tablist` | Move focus across tabs (`Home` / `End` jump to ends; RTL-aware) |
| `Escape` | Modals / Drawers / Menus | Dismiss active overlay and restore focus to invoking control |

### 6.3 Motion & Micro-Interaction Discipline
- **Durations:** `--bss-t-instant: 80ms` (focus/press), `--bss-t-quick: 140ms` (hover, tab switch, stat buttons), `--bss-t-settle: 220ms` (chevron stage advance, drawer reveal).
- **Easing:** `cubic-bezier(0.2, 0, 0, 1)` standard institutional settle; `cubic-bezier(0.4, 0, 1, 1)` crisp exit.
- **Rules:** Transition **explicit properties only** (`background-color`, `border-color`, `color`, `transform`, `opacity`) — never `transition: all`. Wrap all motion in `@media (prefers-reduced-motion: reduce) { transition-duration: 0ms !important; }`.

### 6.4 "Girih-on-Stone, Pure-Paper-on-Sheet" Architectural Grammar (`public/brand/girih-watermark.svg`)
The `96×96` seamless 8-fold Girih/Khatam lattice (`public/brand/girih-watermark.svg`) is an **uncolored etched geometric stone motif** that grounds BSS with authentic Islamic institutional craftsmanship without competing with financial data:
- **Etched Stone Canvas Surfaces (`1.8%` Light / `2.2%` Dark — `--bss-girih-canvas-opacity`):**
  1. Ambient workbench canvas floor (`body::before`, fixed behind crisp solid sheets on `#F6F5F2` Limestone / `#0E131B` Obsidian).
  2. 16-Workspace App Launcher Home floor (`.bss-girih-stone`).
  3. Authentication / Sign-in split panel & Workflow Statusbar ambient margin.
- **Document & Security Surfaces (`2.5%` — `--bss-watermark-opacity`):**
  1. Printable `A4` legal *Akad* contracts, Mudarabah/Waqf certificates, and DPS attestation headers (bank-note anti-tamper feel).
  2. Empty operational states (`.bss-empty`, rendered via CSS `mask-image` tinted by `var(--bss-ink)`).
- **Strictly Pure Solid Surfaces (`0%` Pattern — NEVER Decorated):** Operational Form Sheets (`#FFFFFF` / `#151C27`), Ledger/Data table bodies, KPI card interiors, form inputs, and Forensic Audit Rail text entries.

### 6.5 Single-Source HTML → A4 `@media print` Akad PDF Layout
BSS never maintains separate server PDF templates and web views. Every contract view renders its official legal document structure using `.bss-akad` and prints identically via Headless Chromium (`Playwright` / `Gotenberg`) or browser Print (`Ctrl+P`):
- **Page Geometry:** `@page { size: A4; margin: 18mm 16mm 20mm 16mm; }` with automatic `page / pages` counter in `Source Sans 3` `9pt`.
- **Chrome Stripping:** `.o_main_navbar`, `.o_control_panel`, `.o_form_statusbar`, `.o_audit_rail`, and interactive buttons are hidden (`display: none !important`).
- **Ink & Polarity Lock:** Even if the officer is working in Obsidian-Marine Dark Mode, `@media print` resets surfaces to pure `#FFFFFF`, ink to `#000000`, and switches the Mizan Vault masthead to `100% K` monochrome (`#000000`) over the `2.5%` Girih security watermark (`print-color-adjust: exact`).
- **Governing Language Layout (`UU 24/2009 Pasal 31`):** Indonesian contracts render Bahasa Indonesia as the governing primary column with Arabic or English in a synchronized parallel column or appendix per `governing_language` and `bilingual_layout_mode`.
- **Four-Eyes + DPS Signature Block (`.bss-sig-grid`):** 4-column `break-inside: avoid` attestation block (`Customer / Nasabah`, `Maker / Inputter`, `Checker / Branch Manager`, `DPS Sharia Sign-off`) anchored above the immutable `SHA-256` WORM document hash in `Source Code Pro` `7.5pt` (`doc_registry.documents`).

---

## 7. Governance, Verification & Deliverable Index

All design artifacts inside `BSS_Odoo19_Malang_Edition/` are production-validated and synchronized:

| Deliverable | Path | Verification Contract |
| :--- | :--- | :--- |
| **Master Design System** | `docs/design/DESIGN.md` | Single architectural constitution for Turn-2 Blueprint & Next.js integration |
| **W3C Design Tokens** | `docs/design/brand-tokens.json` | Valid JSON (`json.load`), W3C `$type`/`$value`, Light + Dark + Typography + 16 Workspaces |
| **Tailwind v4 / CSS Layer** | `docs/design/bss-direction-a.tokens.css` | Drop-in for `src/app/globals.css`, LTR/RTL `.odoo-chevron`, Dark Mode, `@media print`, legacy `--mizan-*` bridge |
| **Production Brand SVGs** | `public/brand/*.svg` (8 files) | `xml.etree.ElementTree.parse` clean, zero embedded JSON, 16-workspace sprite + 16px optical favicon + Girih watermark |
| **Interactive Design Lab** | `docs/design/bss_design_preview_lab.html` | Zero-dependency standalone browser preview (Light/Dark, EN/ID/AR RTL, Mizan Vault stress test, 16-workspace launcher, interactive Murabaha & GL workbench) |

### Master Brand-Lock Prompt Block (For Visual Mockups & Component Generation)
```text
DESIGN SYSTEM (LOCKED — BSS DIRECTION A + SYSTEM 3 + CONCEPT A):
Brand: Bank Syariah Simulator (BSS / محاكي البنك الإسلامي)
Mark: Concept A "The Mizan Vault" — two 180-degree symmetric chamfered Marine Navy (#102A4C) vault brackets separated by a 6u negative-space moat around a centered 12x12 Burnished Bronze (#855F26) fulcrum core on a 48x48 even-integer grid. NEVER mirror (scaleX(-1)) in RTL.
Light Surfaces: Warm Limestone (#F6F5F2) canvas, Crisp White (#FFFFFF) sheets, Soft Stone (#EFEDE8) table headers, #E2DFD7 1px hairlines, #7C786E control borders, 6px sheet radius.
Dark Surfaces: Obsidian-Marine (#0E131B) canvas, #151C27 sheets, #1C2433 headers, #2A3446 hairlines, #6D7C94 control borders.
Brand & Accent: Sovereign Marine Navy (#102A4C light / #78ACE8 dark) primary; Burnished Bronze (#855F26 light / #D8B26E dark) strictly restricted to 2px topbar rule, DPS seals, GOLD_G bullion custody, and logo core.
Typography: Source Sans 3 (tnum, lnum) for EN/ID; Noto Sans Arabic (105% scale, letter-spacing: 0, font-synthesis: none) for AR; Source Code Pro (slashed zero) for GL codes, CIF, IBAN, SHA-256.
Odoo-Institutional UX: 46px Navy topbar + 2px Bronze rule, 61px Control Panel with H1 breadcrumbs & 33px Smart Stat Buttons, 41px sticky interlocking Chevrons (>>> LTR / <<< RTL), 63% Form Sheet / 37% (max 530px) Sticky Forensic Audit Rail, 6 semantic accounting triplets, Account 262100 always labeled "صندوق الأموال الخيرية (Dana Kebajikan)".
```
