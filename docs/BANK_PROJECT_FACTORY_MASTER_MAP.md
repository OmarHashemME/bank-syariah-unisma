# Bank Project Factory — Master Architectural Context Map (Read-Only Reference)

> **الغرض:** توثيق دائم ومختصر لخريطة المشاريع المرجعية الـ 10 (`R01_v2` + `P02 → P10` + مسار `P07`) حتى لا تضيع أي معلومة أو قيد هندسي عبر جلسات العمل.
> **تاريخ الفهرسة:** 2026-12-26

---

## 1. الجذر المرجعي الرسمي (`READ-ONLY`)
```text
G:\My Drive\50_Software_and_Engineering_Tooling\Bank_Project_Factory\
```
- تحقّق دائماً من **`00_FACTORY_MASTER_INDEX.json`** أولاً لمعرفة المسارات الرسمية وبصمات `SHA-256`.
- **حظر قراءة صارم:** لا تقرأ أي ملف داخل:
  - `_ARCHIVE_OLD_RUNS\`
  - `00_TOOLS\prompts\projects\`
  - أي مجلد `_DEMOTED_REV*` قديم
- المصادر المعتمدة الوحيدة فقط: **`02_FINAL_CARBON\`** و**`01_ACTIVE_PROJECT\*\passed_for_carbon\`**.

---

## 2. حالة المشاريع المرجعية الـ 10

### أ) النواة الأساسية — `Apache Fineract` (`R01_v2` | `TIER_A`, `Apache-2.0`) — مكتملة 100%
- **Layer 1 AS-IS (الوحدات `01`–`09` مختومة):**
  `02_FINAL_CARBON\R01_v2_fineract_READ_READY\`
- **Layer 2 Deep Cognitive Critiques & Clean-Room PostgreSQL Blueprints (الوحدات الأربع الكبرى مختومة):**
  1. `02_FINAL_CARBON\R01_v2_03_cob_batch_engine_carbon_critique.md` (`61.8 KB`, `164` اقتباساً متحققاً) — أقفال `COB`، `zombie-lock`، تداخل `Inline vs Spring Batch`، وانقسام `Working Capital COB`.
  2. `02_FINAL_CARBON\R01_v2_02_command_maker_checker_carbon_critique.md` (`57.8 KB`, `134` اقتباساً متحققاً) — خط الأوامر، `idempotency`، سباقات `Maker-Checker`، تسريب `ThreadLocal / BusinessDate`، ومزالق `Disruptor`.
  3. `02_FINAL_CARBON\U02_r01_05_savings_deposits_carbon_critique.md` (`81.6 KB`, `149` اقتباساً متحققاً) — تناقضات الدقة في التوفير/الودائع لأجل/الدورية، أخطاء `AVERAGE_DAILY_BALANCE`، وترحيل الأرباح والركود.
  4. `02_FINAL_CARBON\U03_r01_06_loan_progressive_carbon_critique.md` (`91.6 KB`, `162` اقتباساً متحققاً) — انقسام المحركَين `Cumulative vs Progressive`، شلال السداد `HORIZONTAL/VERTICAL`، إعادة التشغيل بأثر رجعي، الرسوم المؤجّلة، التعثر `NPA`، `fineract-investor`، وروابط `origination`.

#### ⚠️ تحفظات تنفيذ إلزامية لمسودة SQL في القسم `C` من `U03` (لا تُنسخ حرفياً!)
1. استبدل القيد الميت `chk_cash_no_accrual_only` على `loan_contract` بمفتاح أجنبي مركّب (`Composite FK`) أو `TRIGGER` فعلي على `loan_deferred_item` يمنع العقود ذات أساس **`CASH`** من إنشاء بنود مؤجّلة.
2. قصر لقطات الجدول الكامل (`projection_version = V + 1`) على أحداث **إعادة التشغيل بأثر رجعي (`Backdated Replay`) فقط** — وليس مع كل سداد طبيعي أمامي — لتفادي تضخم التخزين $O(M^2)$.
3. في `ADV-LOAN-09` و`chk_deferred_conservation`، امنع تخصيص أصل سالب (`-$3`) وافصل تتبّع الاسترداد/العكس (`Clawback/Reversal`) حتى لا تكسر تسويات الرسوم المؤجّلة الأكبر من `unrecognized_amount` قيود `>= 0`.

---

### ب) حزم الأنماط المتخصصة (`01_ACTIVE_PROJECT\<project>\passed_for_carbon\`) — الـ 7/8 مكتملة
كل `.zip` يحتوي بالضبط على 6 ملفات UTF-8 معيارية (`schema.yaml`, `enums.yaml`, `algorithms.md`, `state_machine.md`, `contracts.md`, `test_vectors.yaml`):

| المشروع | النظام ودوره في معماريتنا | المسار الرسمي للـ ZIP (تحت `01_ACTIVE_PROJECT\`) | الطبقة والحالة | ملاحظات معروفة |
| :--- | :--- | :--- | :--- | :--- |
| **`P02`** | **Blnk** (دفتر حديث، حجز `INFLIGHT`، مطابقة تلقائية، `MultiLocker`) | `P02_r04_ext_blnk_reconciliation\passed_for_carbon\U07_r04_blnk_reconciliation_PASSED.zip` | `TIER_A` (`PASSED`) | نظيف (`rev 4`) |
| **`P03`** | **Formance / Numscript** (لغة DSL لتوجيه القيود متعددة الأرجل) | `P03_r05_formance_ledger_numscript\passed_for_carbon\U08_r05_formance_numscript_PASSED.zip` | `TIER_A` (`PASSED`) | نظيف (`rev 3`) |
| **`P04`** | **Beancount / Fava** (جبر دفعات السلع والعملات `Lots`: `FIFO/LIFO/AVG`, `TreeTable`) | `P04_r06_beancount_fava\passed_for_carbon\U09_r06_beancount_fava_ESCALATED_rev4.zip` | `TIER_B` (`ESCALATED`) | خللان طفيفان (`HD-401/402`) موثقان في `audit_reports\` |
| **`P05`** | **Frappe Lending** (تمويل مرتبط بـ ERP، ضمانات/عجز، `DPD/NPA`) | `P05_r07_zeekash_iof_openapi\passed_for_carbon\U10_r07_frappe_iof_PASSED.zip` | `TIER_B` (`PASSED`) | `REOPEN_V2 rev 5` (`67.5 KB`)؛ تجاهل `prev_rev2` المؤرشف |
| **`P06`** | **GoRules ZEN** (رسوم وجداول القرار المفصولة، `rust_decimal` VM) | `P06_r08_gorules_zen\passed_for_carbon\U11_r08_gorules_zen_ESCALATED_rev4.zip` | `TIER_A` (`ESCALATED`) | 4 ملاحظات ذيل طفيفة (`HD-014..017`) موثقة في `rev4_audit.md` |
| **`P08`** | **Mifos X Web App** (واجهات تشغيلية، صلاحيات، شاشات قيود/تحصيل/استيراد) | `P08_r03_ext_mifos_x_ui\passed_for_carbon\U13_r03_mifos_ui_expansion_PASSED.zip` | `TIER_A` (`PASSED`) | نظيف (`rev 3`)؛ Frontend UI فقط |
| **`P09`** | **Bigcapital + Akaunting** (محاسبة SME مزدوجة الأساس `Accrual vs Cash`، مخزون/COGS، تسوية بنكية، ضرائب مركّبة) | `P09_r09_bigcapital_akaunting\passed_for_carbon\U14_r09_dual_basis_cleanroom_PASSED.zip` | `TIER_B` (`PASSED`) | `REOPEN_V2 rev 6` (`95.1 KB`)؛ النواة في `Subsystems 1–8` |
| **`P10`** | **Metabase + Superset** (شجرة استعلام BI `AST`، datasets افتراضية، `RLS OR/AND`، `drill-to-detail`) | `P10_r10_metabase_superset\passed_for_carbon\U15_r10_bi_query_ast_PASSED.zip` | `TIER_B` (`PASSED`) | نظيف (`rev 3`) |

---

### ج) المسار الجاري / القادم — `P07` (`Odoo 20 CE + OCA` | `TIER_B`)
- يُستخرج بشكل منفصل وحدةً بوحدة (`U1`–`U6`: الأمان والزمن ← الأستاذ والضرائب ← البنوك والتسويات ← الإقفال والأصول وMIS ← المهام غير المتزامنة والموافقات وAPI ← العمليات والتقييم) لدعم النواة البنكية وتطبيق محاسبة مستقل محتمل.

---

## 3. قواعد العمل الهندسي والقانوني أثناء التنفيذ
1. **مكتبة مراجع لا نسخ أعمى:** ننتقي الأنماط المُثبتة فقط من `P02`–`P10` (تجنّب «عمارة فرانكنشتاين»)، مع إرساء النواة البنكية أساساً على مخططات `R01_v2 Layer 2`.
2. **التزام صارم بـ `TIER_B Clean-Room`:** للمشاريع `P04`, `P05`, `P09`, `P10` (و`P07` لاحقاً)، ننفّذ من المواصفات السلوكية والثوابت الرياضية فقط — **يُحظر نسخ أي كود مصدري أو مقتطفات `copyleft`**.
3. **القراءة عند الطلب فقط:** لا نُحمّل كل الـ ZIPs دفعةً واحدة؛ نفك فقط الملف المطلوب للوحدة النشطة ونحوّل `Golden Test Vectors / ADV-*` إلى اختبارات آلية حية.
4. **عدم المساس بمجلد المراجع:** لا نعدّل أي ملف داخل `Bank_Project_Factory\` إلا بأمر صريح من عمر.
