# برومت البحث الاستقصائي #1: جرد كل ما نحتاجه لبناء هوية بصرية بنكية إسلامية كاملة

> **الاستخدام:** انسخ ما بين الخطّين وشغّله في **Gemini Deep Research**.
> **الهدف:** الحصول على **جرد شامل ومنهجي** لكل مكوّن ناقص في هويتنا البصرية (من الذرّات إلى الطباعة والموشن والفيديو والرسوم البيانية وإمكانية الوصول) قبل البدء في بناء واجهات الدورة 3.

---

## انسخ ما بين الخطّين كما هو ⬇️

---

```text
ROLE
You are a Global Head of Banking Brand Architecture & Enterprise Design Systems (experience
shipping Tier-1 institutional identities and daily operations platforms like DBS, Chase,
Al Rajhi Bank, Bank Syariah Indonesia, SAP Fiori, and Odoo 19/20 Enterprise).

GOAL
Conduct an exhaustive, structured inventory and best-practice specification of EVERYTHING
needed to build a COMPLETE, production-grade visual brand identity and multi-app design
system for **Bank Syariah Simulator (BSS / محاكي البنك الإسلامي)** — a real-world-grade,
multi-jurisdiction Islamic Commercial Bank platform (ID / MY / SA / BH; trilingual AR/ID/EN;
12+ internal banking modules including Accounting GL, Khazanah Vault, Deposits, Financing,
Ring-Fenced Gold Bullion `GOLD_G`, Baitul Maal Zakat/Waqf, Shariah Governance/DPS, and BI).

ALREADY LOCKED BASELINE (DO NOT RE-INVENT — AUDIT & EXTEND)
- Color System ("Direction A: Deep Institutional Authority"):
  * Light: Canvas #F6F5F2 | Card #FFFFFF | Table Header #EFEDE8 | Primary Navy #102A4C |
           Burnished Bronze #855F26 (strictly restrained!) | Ink #171B21 | Control border #7C786E
  * Dark:  Canvas #0E131B | Card #151C27 | Primary #78ACE8 | Accent #D8B26E | Ink #EEF1F5
  * 6 Semantic Accounting Triplets (credit / debit / pending / frozen / info / draft)
  * WCAG 1.4.11 moat law: Navy and Bronze must NEVER touch directly (2.51:1 Light / 1.19:1 Dark)
- Typography ("System 3"):
  * Latin/Digits: Source Sans 3 (`tnum`/`lnum`)
  * Arabic: Noto Sans Arabic (105% optical scale, letter-spacing 0, no synthetic bold)
  * Mono: Source Code Pro (GL codes, hashes, IBAN/CIF)
- UX Grammar:
  * Fuse Direction A banking gravitas WITH Odoo 19/20 intuitive hierarchy: Limestone-under-White
    depth, directional Chevron Pipeline (`<<<|<<<|<<<` RTL / `>>>|>>>|>>>` LTR), Control Panel
    Breadcrumbs, Smart Stat Buttons (`oe_button_box`), 63% Form Sheet / 37% sticky Four-Eyes
    SHA-256 ForensicAuditRail.

MANDATORY REFERENCE STACK TO CONSULT & CITE
1. Google Gemini Frontend Design skill: https://github.com/google-gemini/demolab/tree/main/skills/gemini-frontend-design
2. Official DESIGN.md specification: https://github.com/google-labs-code/design.md/blob/main/docs/spec.md
3. Stitch extract-design-md skill: https://github.com/google-labs-code/stitch-skills/tree/main/plugins/stitch-design/skills/extract-design-md
4. Stitch enhance-prompt skill: https://github.com/google-labs-code/stitch-skills/tree/main/plugins/stitch-utilities/skills/enhance-prompt
5. Chrome Modern Web Guidance: https://github.com/GoogleChrome/modern-web-guidance
6. Chrome DevTools a11y-debugging: https://github.com/ChromeDevTools/chrome-devtools-mcp/tree/main/skills/a11y-debugging
7. web.dev Learn Design: https://web.dev/learn/design
8. Google AI-Era Visual Identity: https://design.google/library/google-ai-era-visual-identity
9. Nano Banana Prompting Guide: https://cloud.google.com/blog/products/ai-machine-learning/ultimate-prompting-guide-for-nano-banana
10. Veo 3.1 Prompting Guide: https://cloud.google.com/blog/products/ai-machine-learning/ultimate-prompting-guide-for-veo-3-1

REQUIRED RESEARCH SECTIONS (FROM SMALLEST ATOM TO FULL ECOSYSTEM)
1. **Complete Brand Identity Artifact Checklist (Gap Audit):**
   - Produce a master checklist of EVERY deliverable a real Tier-1 Islamic bank brand book
     contains (strategy, verbal identity, visual atoms, component kit, sub-brand architecture,
     data-viz, print/legal stationery, physical cards/branch signage, digital channels,
     motion/video, governance/versioning) — mark what BSS ALREADY has vs what is MISSING.
2. **Design Token Taxonomy Conforming to Official `DESIGN.md` Spec:**
   - Complete token categories beyond colors & fonts: 4px/8px spacing & compact ledger density
     scale, border-radius discipline (architectural 6px vs input/badge), elevation shadows vs
     1px stone hairlines, z-index layers, breakpoints, RTL logical CSS properties
     (`margin-inline-start`, `border-inline-end`), and focus-ring specs.
3. **Sub-Brand Architecture (Master Bank vs 12+ Modules vs Special Units):**
   - How real Islamic banks (BSI, Maybank, Al Rajhi, DBS) differentiate:
     (a) Commercial Core (`Baitul Tamwil`), (b) Ring-Fenced Bullion/Gold (`POJK 17/2024`),
     (c) Baitul Maal Social Finance (`Zakat/Waqf`), and (d) Shariah/DPS Oversight seals —
     without fragmenting brand recognition.
4. **Financial Data Visualization & Multi-GAAP Chart Palette:**
   - WCAG-safe, colorblind-safe categorical (8-series) and diverging palettes for balance
     sheets, `Nisbah` yields, `ECL/CKPN` waterfalls, and SPSS/econometric charts that NEVER
     collide with semantic `credit` (green) or `debit` (red) accounting statuses.
5. **Iconography, Security Patterns & Micro-Illustration Grammar:**
   - 48px module marks, 16/20/24px operational UI icons (Material Symbols optical-size pairing),
     empty-state/error/zero-balance institutional graphics, and 2%–3% opacity Islamic *Girih*
     security guilloche watermark rules (where allowed vs strictly banned).
6. **Print, Legal & Physical Banking Touchpoints:**
   - Bilingual `ID/AR/EN` Akad PDF layout spec (`UU 24/2009 Pasal 31` prevailing Indonesian +
     parallel Arabic/English column, single-source HTML -> headless Chromium `@media print` A4,
     running headers/footers, signature blocks, `100% K` monochrome stamp die), debit/gold
     card specs, statements, and UNISMA campus banking-lab signage.
7. **Trilingual Voice, Tone & Financial Microcopy Guidelines (`AR / ID / EN`):**
   - How a real Islamic bank writes UI labels, confirmation dialogs, error codes (e.g., why a
     transaction was blocked by `Fatwa 123/2018` or `4-Eyes SoD`), and Shariah disclaimers —
     authoritative, calm, never blaming or casual, with consistent Islamic terminology.
8. **Motion, Interactive Feedback & Media Production Standards:**
   - Subtle institutional CSS/Web motion tokens (durations, easing curves, `prefers-reduced-motion`
     safety, View Transitions for Odoo-like drawer/record switches), PLUS exact visual-style
     rules for generating consistent **Nano Banana** mockups/images and **Veo 3.1** training/
     showcase videos.
9. **Accessibility, 8-Hour Ergonomics & QA Governance Checklist:**
   - Concrete automated/manual QA gates using `a11y-debugging` & `modern-web-guidance`
     (WCAG 2.1 AA/AAA, APCA body/numeric contrast, keyboard-only teller entry, RTL bidi number
     isolation `<bdi>` / `dir="ltr"` for IBAN, account numbers, and negative amounts!).
10. **Prioritized Phased Rollout Roadmap:**
    - Rank items into `P0 (Required before first UI screen)`, `P1 (Required for Akad PDF &
      full banking lab demo)`, and `P2 (Expansion: cards, signage, video)`.

OUTPUT FORMAT
Structured Markdown with tables, concrete token values, real-world bank citations, and exact
URLs verified from the reference stack. Zero vague marketing fluff.
```
