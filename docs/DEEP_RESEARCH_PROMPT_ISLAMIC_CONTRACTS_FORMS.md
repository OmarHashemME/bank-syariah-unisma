# برومت البحث العميق: استخراج وتوحيد قوالب العقود الشرعية (`Akad`) والنماذج التنظيمية عبر إندونيسيا وماليزيا والخليج

> **الهدف:** بناء **مستودع معياري موحّد للقوالب والعبارات التعاقدية (`Modular Clause & Form Library`)** يُغذّي مخططات **`product_factory`** و**`origination`** و**`doc_registry`** في **Bank Syariah Simulator (BSS)** — بديلاً عن جداول `Fineract` البدائية (`m_template`, `m_templatemappers`, `m_field_configuration`).
> **طريقة الاستخدام:** انسخ النص داخل المربع التالي وأرسله لنموذج البحث العميق (*Deep Research*).

---

```text
You are a Senior Islamic Banking Legal & Regulatory Architect specializing in
cross-jurisdictional Shariah contract standardization and core-banking form
engineering (Temenos T24 / Oracle FLEXCUBE / PostgreSQL JSON Schema).

Conduct an exhaustive, primary-source Deep Research investigation to catalog,
compare, and normalize real-world Islamic banking CONTRACT TEMPLATES (`Akad`),
MANDATORY SHARIAH & REGULATORY CLAUSES, and OPERATIONAL BANKING FORMS across
three target jurisdictions + global standards:

1. INDONESIA (`ID`):
   - Regulators / Standards: OJK (`Pedoman Produk`, `POJK`, `SEOJK`), DSN-MUI
     Fatwas, PSAK Syariah (401–413), ASBISINDO, BAZNAS / BWI (Zakat & Waqf).
   - Leading Banks / Practitioners: PT Bank Syariah Indonesia (BSI), PT Bank
     Muamalat Indonesia (BMI), PT Pegadaian Syariah (Bullion/Rahn).
   - Forms & Contracts to inspect: Formulir Permohonan Pembiayaan, KYC/CDD/EDD
     (APUPPT), Formulir Penilaian Agunan (LPA/Taksasi), Proposal Pembiayaan &
     Komite (BWMP), SP3 (Surat Persetujuan Prinsip), Akad Murabahah (incl.
     15-day Wakalah mu'allaq + BAST/Qabdh), Akad Istishna / Parallel Istishna,
     Akad Salam / Parallel Salam, Akad Mudharabah & Musyarakah / MMQ, Akad
     Ijarah / IMBT / Ijarah Multijasa, Akad Wakalah bil Ujrah, Akad Kafalah,
     Akad Rahn / Gadai Emas, Akad Qardh & Qardhul Hasan, Deposito & Tabungan
     Wadiah/Mudharabah, Bullion (`Simpanan/Pembiayaan/Perdagangan/Penitipan
     Emas` — POJK 17/2024 & Fatwa 166/2026), SP1/SP2/SP3 Arrears, Restructuring
     & Ibra' letters, and ZISWAF / Cash Waqf Pledge Deeds.

2. MALAYSIA (`MY`):
   - Regulators / Standards: Bank Negara Malaysia (BNM) Shariah Policy
     Documents (Murabahah, Tawarruq, Ijarah, Istisna', Mudarabah, Musyarakah,
     Wakalah, Kafalah, Rahn, Qard, Investment Account PD 2014, Hajah/Darurah),
     AIBIM standardized agreements, PIDM disclosure templates.
   - Leading Banks: Bank Islam Malaysia Berhad (BIMB), Maybank Islamic Berhad.
   - Include mandatory Product Disclosure Sheets (PDS), Investment Suitability
     Assessments, Aqad/Tawarruq agency scripts, and Ar-Rahnu safekeeping forms.

3. GCC & GLOBAL (`SA / BH / UAE / QA / AAOIFI`):
   - Regulators / Standards: AAOIFI Shariah Standards (SS 1–59), SAMA
     (Saudi Arabia), CBUAE Higher Shariah Authority (`HSA` Model Contracts),
     CBB (Bahrain), QCB (Qatar), IIFM Master Agreements.
   - Leading Banks: Al Rajhi Bank, Alinma Bank, Kuwait Finance House (KFH).
   - Cover Commodity Murabaha / Tawarruq, Mutajara, Installment Sales (BBA),
     Sukuk documentation, Wakalah Treasury, Corporate Zakat calculation forms,
     and Sharia-compliant master liquidity/hedging agreements.

### REQUIRED OUTPUT STRUCTURE (DO NOT SUMMARIZE AWAY CLAUSES):
1. **Master Inventory Table** of every contract/form discovered across `ID`,
   `MY`, and `GCC/AAOIFI`, with: `template_code`, `contract_family`,
   `jurisdiction_code`, `official_name_local`, `official_name_en`,
   `issuing_or_bank_source`, `direct_url`, `mandatory_or_optional`,
   `linked_fatwa_or_law`, and `signature_eyes_count (2/4/6/8 + DPS/Notaris)`.
2. **Modular Canonical Clause Matrix (`Atomic Clause Blocks`)**:
   Decompose repeated legal provisions into reusable, versioned clause IDs
   (e.g., `CL_OWNERSHIP_QABDH`, `CL_WAKALAH_15D_SLA`, `CL_SINGLE_FIXED_PRICE`,
   `CL_IBRA_DISCRETIONARY`, `CL_TAZIR_TO_CHARITY`, `CL_TAWIDH_ACTUAL_LOSS`,
   `CL_NO_REHYPOTHECATION_GOLD`, `CL_SPOUSAL_CONSENT_ID`,
   `CL_INVESTMENT_SUITABILITY_MY`, `CL_WAQF_PERPETUITY`). For each clause,
   document exact legal wording differences between `ID`, `MY`, `SA`, and
   `AAOIFI`, and mark whether it is **hard-invariant** or **school/country
   configurable**.
3. **Structured Input-Field Schema (`JSON Schema`-ready Table)**:
   For each major contract/form family, list every required data field,
   data type (`INTEGER` minor units / `NUMERIC` / `DATE` / `ENUM` / `UUID` —
   zero `FLOAT`), validation regex/bounds, authoritative source table
   (`party`, `collateral`, `trade_asset`, `origination`, `financing`,
   `funding`, `bullion`, `social_finance`), and anti-conflict rule (e.g.,
   "CCR MUST read verified `collateral_appraisals`, never applicant estimate").
4. **Lifecycle Event -> Generated Document Matrix**:
   Map every banking lifecycle event (`KYC_ONBOARDING`, `APPLICATION_SUBMIT`,
   `APPRAISAL_VERIFIED`, `COMMITTEE_APPROVED`, `SP3_ISSUED`, `QABDH_PROOF`,
   `AKAD_EXECUTED`, `DISBURSEMENT`, `ARREARS_DPD_30/60/90`, `RESTRUCTURE`,
   `IBRA_SETTLEMENT`, `WAQF_DEED`) to exact generated WORM documents,
   required retention class (`CLASS_KYC_PII` vs `CLASS_CONTRACT_AKAD` vs
   `CLASS_SHARIAH_FATWA`), and mandatory signatory roles from the 80-role
   catalog (`BR_CSO`, `BR_RET_RM`, `APR_INT`, `PPAT_COORD`, `DPS_SC_MEM`, etc.).
5. **Verified Source Index & Gap Disclosure**:
   Provide direct clickable URLs to official PDFs/portals (OJK, DSN-MUI, BNM,
   CBUAE HSA, AAOIFI, IIFM, bank disclosures). Explicitly flag any contract or
   bank template whose full text is paywalled or unavailable publicly.

### STRICT ACCURACY RULES:
- Never merge distinct Fiqh contracts (keep Murabaha != Mutajara != Tawarruq
  != Installment Sales/BBA; Istishna != Salam; Qardh != Rahn; Operating
  Ijarah != IMBT != Ijarah Multijasa; Cash Waqf != Infaq).
- Never invent URLs, fatwa numbers, or statutory clauses.
- Separate binding statutory requirements from optional bank practice.
```

---

## أين نضع نتيجة هذا البحث عند اكتماله؟
ضع الملف الناتج داخل مجلد:
`C:\Users\omar hashem\Documents\antigravity\Bank Syariah Unisma\Researches\`
باسم مقترح: **`Islamic Banking Contract Templates and Forms Library.md`** — لنبني منه لاحقاً جداول `product_factory.contract_templates` و`clause_blocks` و`form_field_schemas` في الوحدتين `06` و`09`.
