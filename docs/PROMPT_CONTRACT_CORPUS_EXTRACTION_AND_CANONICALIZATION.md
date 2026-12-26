# برومت المرحلة الثانية: استخراج وتوحيد مكتبة العقود الإسلامية (Contract Corpus Extraction & Canonicalization)

> **لماذا هذا الملف؟** البحث الأول [Islamic Banking Contract Standardization.docx](../../Researches/Islamic%20Banking%20Contract%20Standardization.docx) أعطانا **الخريطة**: `67` قالباً/نموذجاً، `20` بنداً قياسياً (`clause_id`)، `47` حقل إدخال، `17` حدثاً في دورة حياة العقد، `40` مصدراً رسمياً، و`8` فجوات مدفوعة/مغلقة.
> لكنه **لم ينزّل النصوص الكاملة ولم يفككها**. هذا البرومت يحوّل الخريطة إلى **بيانات مهيكلة قابلة للتحقق** ثم يوحّدها.
>
> **أين يُشغَّل؟** في **Antigravity** (وكيل لديه طرفية + متصفح + ملفات)، وليس في «Deep Research» العادي؛ لأن المطلوب تنزيل ملفات وحساب بصمات وتخزين مخرجات منظّمة على القرص. يمكن تقسيمه على عدة جلسات بفضل ملف الحالة `00_STATE.json`.
>
> **قاعدة ذهبية:** البرومت لا يكتب أي شيء داخل قاعدة البيانات. ناتجه ملفات `JSONL/YAML` فقط، تُراجع ثم تُحوّل لاحقاً إلى `Slice` في `product_factory` / `doc_registry`.

---

## انسخ ما بين الخطّين كما هو ⬇️

---

```text
ROLE
You are a meticulous Islamic-finance legal-data engineer. You convert official Islamic banking
contracts, product guidelines, fatwas and bank forms into verifiable structured data, then
canonicalize them into ONE trilingual (ar / id / en) clause library. You never invent legal text.

INPUTS (read-only)
1. Seed map: "Researches/Islamic Banking Contract Standardization.docx"
   - Table 0 = 67 template rows (template_code, contract_family, jurisdiction_code, direct_url, ...)
   - Table 1 = 20 canonical clause blocks (clause_id x ID/MY/GCC/AAOIFI wording)
   - Table 2 = 47 input fields (field_name, data_type, validation, source table, anti-conflict rule)
   - Table 3 = 17 lifecycle events -> generated WORM documents + signatory roles
   - Table 4 = 40 verified official sources (jurisdiction, authority, title, direct_url)
   - Table 5 = 8 paywall / member-gated gaps
2. Existing DB vocabulary you MUST reuse (do not invent parallel codes):
   - roles: security_iam.roles (80 role_codes — use EXACT live codes from
     supabase/migrations/005_seed_80_roles_i18n_handbook_and_permissions.sql, e.g. BR_CSO,
     BR_TELLER, BR_BOSM, DPS_SC_MEM, SH_SEC, SH_COMP_OFF, SH_RISK_OFF, SH_INT_AUD, LEG_COUNSEL,
     EXT_SH_REV — NEVER invent a bare "DPS" code!)
   - jurisdictions: ID, MY, SA, BH (+ AE, QA allowed as extension codes)
   - retention classes: CLASS_KYC_PII, CLASS_CONTRACT_AKAD, CLASS_FINANCIAL_ARCHIVE,
     CLASS_SHARIAH_FATWA, CLASS_AUDIT_LOG
   - fatwa codes: ref_data.shariah_fatwa_registry (e.g. DSN_04_2000, DSN_111_2017, DSN_123_2018)
   - GL codes: accounting.gl_accounts (240 Fiqh-pure codes) — reference only, never redefine.

OUTPUT ROOT (OUTSIDE THE APP GIT REPO — NEVER place raw PDFs inside BSS_Odoo19_Malang_Edition/!)
Write everything under:  c:\Users\omar hashem\Documents\antigravity\Bank Syariah Unisma\Contract_Corpus\
  00_local_gold_baseline/       copies of Omar's 3 real UNISMA/BSI supervisor PDFs (read-only)
  00_STATE.json                 resumable checkpoint (stage, last processed source_id, counts)
  01_manifest/sources.jsonl     one row per source
  02_raw/<source_id>/           downloaded original file (pdf/docx/html) — never edited
  03_text/<source_id>.md        faithful text extraction with page anchors [[p.12]]
  04_segments/<source_id>.jsonl atomic clause segments
  05_fields/<source_id>.jsonl   variables / blanks found in the document
  06_canonical/clauses.jsonl    unified canonical clause library
  06_canonical/variants.jsonl   jurisdiction / bank-specific variants of each canonical clause
  06_canonical/fields.jsonl     unified field dictionary (JSON-Schema ready)
  06_canonical/templates.jsonl  template = ordered list of clause_ids + required fields
  06_canonical/assembly_rules.jsonl  "when X then include clause Y" decision rows
  07_reports/coverage.md, conflicts.md, gaps.md, review_queue.md

=====================================================================
STAGE 0 — MANIFEST (no downloading yet)
=====================================================================
Build 01_manifest/sources.jsonl by merging:
  (a) LOCAL_GOLD_BASELINE (priority P0_LOCAL_GOLD): Dr. Alfian's 3 real UNISMA/BSI class PDFs
      placed in 00_local_gold_baseline/ (Formulir_Permohonan_Pembiayaan_Terisi_Omar.pdf,
      2._Formulir_Penilaian_Agunan_-_Omar_14-12-2026.pdf,
      3._Proposal_Pembiayaan_-_Omar_21-12-2026.pdf) — mark access_status=LOCAL_FILE.
  (b) docx Table 0 + Table 4 (dedupe by URL).
Fields per row:
  source_id (S0001...), jurisdiction_code, authority_or_bank, document_title,
  document_kind (LOCAL_GOLD_BASELINE | REGULATION | FATWA | OJK_PRODUCT_GUIDELINE |
                 BANK_CONTRACT_TEMPLATE | BANK_FORM | DISCLOSURE_RIPLAY | STANDARD_AAOIFI | OTHER),
  contract_family, direct_url, language_original, access_status (LOCAL_FILE | OPEN | GATED | PAYWALLED | DEAD),
  linked_template_codes[], priority (P0_LOCAL_GOLD / P1 core 5 contracts / P2 / P3)
PRIORITY P0_LOCAL_GOLD + P1 = Dr. Alfian's 3 baseline forms, plus Wadiah, Mudharabah deposit
(Tabungan/Deposito), Murabahah, Ijarah/IMBT, Rahn Emas — plus their KYC + application + disclosure
(RIPLAY) forms. Process P0 + P1 fully before touching P2/P3.
STOP after Stage 0 and print a table: counts by jurisdiction x document_kind x access_status.

=====================================================================
STAGE 1 — ACQUIRE (one source at a time, resumable)
=====================================================================
For each OPEN source in priority order:
  - Download the original into 02_raw/<source_id>/ ; record http_status, landing_url, final_url,
    content_type, byte_size, sha256, retrieved_at_utc into sources.jsonl.
  - Many official OJK/BNM/SAMA/BSI URLs are HTML landing pages rather than direct PDFs: follow at
    most 1 hop on the EXACT same official domain to locate and download the official PDF/DOCX,
    recording both landing_url and final_url.
  - If the page needs login, payment, membership, or shows a CAPTCHA / bot check:
    DO NOT bypass. Mark access_status=GATED/PAYWALLED, note it in 07_reports/gaps.md, continue.
  - If the URL is dead: try ONE official search on the same authority domain; if not found,
    mark DEAD. Never substitute an unofficial mirror without flagging source_trust=SECONDARY.
  - Update 00_STATE.json after EVERY source.

=====================================================================
STAGE 2 — FAITHFUL TEXT EXTRACTION
=====================================================================
  - Convert to Markdown in 03_text/<source_id>.md, preserving numbering (Pasal 1, Pasal 2 / Article,
    المادة), headings, tables, and page anchors [[p.N]].
  - Scanned PDF -> OCR; mark ocr_confidence and list low-confidence pages.
  - NEVER paraphrase at this stage. Text must be verbatim.

=====================================================================
STAGE 3 — SEGMENTATION INTO ATOMIC CLAUSES
=====================================================================
Split each document into the smallest legally self-contained units. One row per segment:
  segment_id (<source_id>-C001), source_id, page_ref, heading_path ("Pasal 7 > Ayat 2"),
  verbatim_text, language,
  clause_function (DEFINITIONS | PARTIES | OBJECT_ASSET | PRICE_MARGIN | NISBAH_PROFIT_SHARE |
                   OWNERSHIP_QABDH | WAKALAH_AGENCY | DELIVERY | PAYMENT_SCHEDULE | EARLY_SETTLEMENT_IBRA |
                   LATE_PAYMENT_TAZIR | TAWIDH_COMPENSATION | COLLATERAL_RAHN | INSURANCE_TAKAFUL |
                   DEFAULT_EVENTS | RESTRUCTURING | TERMINATION | DISPUTE_RESOLUTION | GOVERNING_LAW |
                   FORCE_MAJEURE | DATA_PRIVACY | TAX | FEES_UJRAH | DORMANCY | WAAD_PROMISE |
                   OWNERSHIP_TRANSFER_IMBT | SIGNATURES | OTHER),
  contract_family, jurisdiction_code,
  obligations[] : {party: BANK|CUSTOMER|GUARANTOR|AGENT|SUPPLIER, duty, condition, deadline}
  prohibitions[], numeric_parameters[] : {name, value, unit, bound_type: MIN|MAX|FIXED}
  cited_authorities[] : exact fatwa / regulation numbers as written
  candidate_clause_id : best match among the 20 seed clause_ids or "NEW"
  match_confidence : 0-100, and a one-line justification.

=====================================================================
STAGE 4 — FIELD / VARIABLE EXTRACTION
=====================================================================
Every blank, placeholder or variable in templates/forms ("Rp ......", "Nama Nasabah", "[●]",
dotted lines, checkboxes) becomes one row:
  field_occurrence_id, source_id, page_ref, label_verbatim, inferred_field_name (snake_case),
  data_type (TEXT|UUID|DATE|BIGINT_MINOR|BPS_INT|ENUM|BOOL|JSON), unit (IDR minor, bps, days, gram),
  required (Y/N), mapped_db_table.column if obviously known, else null.
MONEY = BIGINT minor units; RATES/NISBAH = integer basis points. ZERO FLOAT, ever.

=====================================================================
STAGE 5 — CANONICALIZATION (the smart unification)
=====================================================================
Goal: thousands of segments -> a small library of canonical clauses + controlled variants.
Algorithm (hybrid Python-first + LLM-per-bucket — NEVER dump thousands of segments into one prompt):
 5.1 FIRST run a deterministic Python script to partition 04_segments/*.jsonl into small bucket
     files grouped by (contract_family, clause_function), splitting any large group into chunks
     of AT MOST 20 segments per batch file (e.g., 05_buckets/<family>__<function>__p01.jsonl).
 5.2 THEN process ONE bucket batch at a time and cluster by legal meaning (obligations +
     prohibitions + numeric parameters), NOT by wording. Two segments are the SAME canonical
     clause only if they impose the same duties on the same parties under the same conditions.
 5.3 For each cluster create ONE canonical clause:
       canonical_clause_id (CL_<FUNCTION>_<TOPIC>_v1; reuse a seed clause_id when it matches),
       legal_meaning_summary (plain neutral English),
       parameters[] with defaults and per-jurisdiction bounds,
       text_ar, text_id, text_en  (drafted neutrally from the verbatim sources; placeholders as
                                   {{field_name}}; Indonesian text must be legally usable as-is),
       sharia_basis[] (fatwa/standard codes), regulatory_basis[],
       source_segment_ids[] (provenance — mandatory, min 1),
       review_status = DRAFT_NEEDS_DPS_REVIEW
 5.4 Differences that matter legally become VARIANTS, not new clauses:
       variant_id, canonical_clause_id, jurisdiction_code, bank_or_authority, difference_type
       (PARAMETER | EXTRA_CONDITION | DIFFERENT_PARTY_DUTY | MADHHAB_POSITION | PROHIBITED_HERE),
       variant_text_ar/id/en, source_segment_ids[].
 5.5 Fiqh-separation guard (non-negotiable): NEVER merge clauses across different akad even if
     the wording looks similar. Keep separate: Murabahah vs Tawarruq (two sales) vs Mutajarah;
     Istishna vs Salam; Qardh vs Rahn (Rahn is a security contract, Qardh is a loan);
     Ijarah vs IMBT vs Musyarakah Mutanaqisah; Wadiah yad dhamanah vs Mudharabah deposit.
     Late-payment Ta'zir ALWAYS routes to charity (Fatwa DSN 123/2018), never bank income;
     Ta'widh only for actual, documented loss.
 5.6 Conflicts (sources disagree, or a bank template contradicts a fatwa) go to
     07_reports/conflicts.md with both texts side by side — do not silently pick one.

=====================================================================
STAGE 6 — TEMPLATES & ASSEMBLY RULES
=====================================================================
 - templates.jsonl: template_code, contract_family, jurisdiction_code, languages,
   governing_language ("id" | "ar" | "en" — MUST be "id" for Indonesia per UU 24/2009 Pasal 31!),
   bilingual_layout_mode ("ID_PRIMARY_SIDE_BY_SIDE" | "AR_PRIMARY_SIDE_BY_SIDE" | "SINGLE_LANG"),
   prevailing_text_clause_id,
   ordered clause list [{canonical_clause_id, variant_rule, mandatory}], required field list,
   signatory_roles (EXACT role_codes verified against 005_seed_80_roles_i18n_handbook_and_permissions.sql —
   e.g. DPS_SC_MEM, NOT bare "DPS"!), signature_eyes_count, retention_class,
   lifecycle_event that generates it.
 - assembly_rules.jsonl as decision-table rows (GoRules-ZEN friendly):
   rule_id, inputs {jurisdiction_code, contract_family, channel, has_wakalah, collateral_type,
   customer_type, amount_band}, output {include_clause_ids[], variant_ids[]}, priority, source.
 - fields.jsonl: merged field dictionary with JSON-Schema (Draft 2020-12) per field, reusing the
   47 seed fields first; every field lists the templates that need it.

=====================================================================
STAGE 7 — QUALITY GATES (must pass before declaring done)
=====================================================================
 Q1 Provenance: 100% of canonical clauses and variants have >=1 source_segment_id.
 Q2 Trilingual: 100% of canonical clauses have non-empty text_ar, text_id, text_en with the SAME
    set of {{placeholders}}.
 Q3 Fields: every {{placeholder}} exists in fields.jsonl.
 Q4 Fiqh guard: zero clusters mixing two different akad families.
 Q5 Money/rates typed BIGINT_MINOR / BPS_INT only.
 Q6 Coverage report: per P1 contract, list which of the 20 seed clauses were confirmed, changed,
    missing, or newly discovered.
 Q7 Review queue: every clause with match_confidence < 80 or OCR doubts listed for human (Omar /
    DPS supervisor) review.
 Q8 Legal prevalence & IAM integrity: 100% of ID templates set governing_language="id" with
    prevailing_text_clause_id populated; 100% of signatory_roles codes exist verbatim in
    supabase/migrations/005_seed_80_roles_i18n_handbook_and_permissions.sql.

WORKING RULES
 - Process P1 end-to-end (Stages 1-7) first, show results, then ask before P2/P3.
 - Print a short progress line after each source: [S0007] OPEN 23 pages -> 41 segments, 18 fields.
 - Never fabricate URLs, article numbers, fatwa numbers, or quotes. If unsure, mark UNVERIFIED.
 - Never bypass logins, paywalls or CAPTCHAs. Respect robots / terms of the authority site.
 - Keep originals untouched; all transformation outputs are new files.
```

---

## ماذا ستحصل عليه بعد التشغيل؟ (ولماذا هذا التصميم)

| المرحلة | الناتج | لماذا؟ |
| :-: | :--- | :--- |
| `0–1` | `sources.jsonl` + الملفات الأصلية + `sha256` | إثبات أن كل نص جاء من مصدر حقيقي في تاريخ محدد (نفس فلسفة `doc_registry`). |
| `2–3` | نصوص حرفية + بنود ذرّية مصنّفة بوظيفتها | لا توحيد قبل تفكيك؛ وإلا نوحّد كلاماً لا نفهم بنيته. |
| `4` | قاموس الحقول من الفراغات الفعلية في النماذج | هذه الحقول هي ما سيُعبّأ تلقائياً من قاعدة البيانات أو من نموذج الموظف. |
| `5` | مكتبة البنود الموحّدة + الاختلافات (`variants`) | التوحيد **بالمعنى القانوني لا بالألفاظ**، مع حارس فقهي يمنع خلط العقود (درس جدول الحسابات). |
| `6` | القوالب + قواعد التجميع | هي «الوصفة» التي يبني منها النظام العقد لكل دولة وعقد وقناة. |
| `7` | بوابات جودة + طابور مراجعة | لا شيء يدخل الإنتاج بلا مراجعة شرعية (`DPS`) ومراجعتك أنت. |

> **ملاحظة صريحة:** هذا البرومت كبير، فلا تتوقع إنهاءه في جلسة واحدة. التصميم مقصود ليكون **قابلاً للاستئناف** عبر `00_STATE.json`؛ ابدأ بأولوية `P1` (5 عقود ذهبية) فقط.
