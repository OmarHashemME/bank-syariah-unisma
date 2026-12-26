# دفتر القرارات المعمارية: من `Apache Fineract` إلى `Supabase (PostgreSQL 17.12)`

> **المشروع:** Bank Syariah Simulator (BSS) — النواة البنكية الإسلامية (مرجعية إندونيسيا `OJK / POJK / DSN-MUI / PSAK 401–413` مع قابلية توسّع محايدة لـ `AAOIFI` وماليزيا والسعودية).
> **القاعدة الحاكمة:** لا يُنشأ أي جدول في `supabase/migrations/` إلا بناءً على قرار صريح مسجّل هنا من عمر.
> **مفاتيح القرار:** `KEEP` (اعتماد كما هو) | `ADAPT` (اعتماد مع تعديل شرعي/هندسي) | `DEFER` (تأجيل لمرحلة أو وحدة لاحقة) | `SKIP` (رفض / استبدال) | `PENDING_REVIEW` (لم تُراجع بعد).

---

## حالة التقدّم عبر وحدات `Apache Fineract` (9 وحدات — 280 جدولاً نشطاً)

| الوحدة | اسم الوحدة | الجداول | الحالة |
| :-: | :--- | :-: | :---: |
| **01** | `01_accounting_gl_and_product_mapping` | 19 | **`✅ SEALED & LIVE (Slices 001 + 002 + 003)`** |
| **02** | `02_command_maker_checker_and_business_date` | 84 | **`✅ SEALED & LIVE (Slices 004 + 005)`** |
| **03** | `03_cob_batch_engine` | 11 | **`✅ SEALED & LIVE (Slice 006)`** |
| **04** | `04_teller_and_cash_management` | 3 | **`✅ SEALED & LIVE (Slice 007)`** |
| **05** | `05_savings_and_term_deposits` | 35 | **`✅ SEALED & LIVE (Slices 008 + 009)`** |
| **06** | `06_loan_and_progressive_loan_engine` | 77 | `PENDING_REVIEW` |
| **07** | `07_shares_and_member_equity` | 9 | `PENDING_REVIEW` |
| **08** | `08_clients_groups_jlg_and_collections` | 14 | `PENDING_REVIEW` |
| **09** | `09_bulkimport_surveys_campaigns_reports` | 28 | `PENDING_REVIEW` |

---

## المعمارية الكلية المعتمدة (البحث الرابع — `17-Schema Strict DAG`)

**تاريخ الاعتماد:** 2026-12-23  
**المرجع:** `Researches/Islamic Core Banking PostgreSQL Blueprint.md` + `Islamic Core Banking PostgreSQL Blueprint.docx` (مع قرار عمر بفصل `security_iam` عن `platform_ops` لتصبح **17 `Schema`** في 6 طبقات `T0 → T5` بلا أي مفاتيح أجنبية دائرية).

| الطبقة | الـ `Schema` | النطاق والملكية |
| :-: | :--- | :--- |
| **`T0`** | `ref_data` | الكيانات القانونية، الفروع، العملات، التقويم الهجري/الميلادي، سجل الفتاوى، معايير الدول (عقدة جذرية بلا `FK` خارجة). |
| **`T1`** | `party`, `accounting`, `doc_registry`, `security_iam`, `platform_ops` | العميل الموحد `CIF`؛ دفتر الأستاذ `Multi-GAAP` (**صفر `FK` نحو أي جدول تشغيلي**)؛ فهرس `WORM/SHA-256` بلا `BYTEA`؛ الحوكمة والصلاحيات (`roles` + `role_handbook`)؛ طوابير `$NAU/$HIS` و`outbox_events`. |
| **`T2`** | `product_factory` | مصنع العقود الشرعية والمنتجات (`Temenos AA` + `FLEXCUBE Event → Role-to-Head` + `PG17 JSON_TABLE()`). |
| **`T3`** | `collateral`, `trade_asset`, `origination` | الضمانات (`KJPP / HT-el / AYDA`)؛ الأصول الحقيقية المرتبطة بالصفقة (`Qabdh` ومهلة `15` يوماً للوكالة)؛ مسودات التمويل (`LOS`). |
| **`T4`** | `funding`, `financing`, `bullion`, `social_finance`, `cash_payment`, `treasury` | الودائع و`Dana` و`PDS`؛ العقود الحية (`AA`)؛ السبائك والذهب المعزول (`POJK 17/2024 Pasal 17 & 23`)؛ بيت المال المعزول (`Fatwa 123/2018`)؛ الخزينة والصرافة والمدفوعات؛ سوق النقد `PUAS` والصكوك. |
| **`T5`** | `reporting` | `Star Schema` والشجرات متعددة المعايير (`ltree`) والتقارير التنظيمية (`PSAK 401 Rev. 2025`, `OJK`, `AAOIFI`, `BNM/MFRS`, `SAMA/IFRS`). |

> **حالة التنفيذ:** جميع الـ 17 `Schema` مُنشأة حيّاً على Supabase (`Slice 002` — [002_schema_topology_and_multi_gaap_reporting.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/migrations/002_schema_topology_and_multi_gaap_reporting.sql)) ومُختبرة `9/9 PASS` ([002_verify_schema_and_multi_gaap.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/verify/002_verify_schema_and_multi_gaap.sql)).

---

## الوحدة 01: `01_accounting_gl_and_product_mapping` (19 / 19 جدولاً)

**تاريخ الاعتماد:** 2026-12-23 | **تاريخ اكتمال `Slices 001 + 002` حيّاً:** 2026-12-23
**المراجع العلمية المدمجة:**
- `Researches/Islamic Core Banking GL Architecture.md` (`BASE_0L` + Extension Delta Ledgers + `Atomic Leaf COA` + `ltree` Star Schema + `POJK 17/2024` + `POJK 2/2022 Pasal 43` + `PSAK 401 Rev. 2025 / PSAK 413`).
- `Researches/Temenos T24 Islamic Core Architecture.md` (`LIVE / $NAU / $HIS` + `INAU → POSTED → REVERSED` + `INPUTTER ≠ AUTHORISER` + `Hub-and-Spoke RAK`).
- `Researches/Islamic Core Banking PostgreSQL Blueprint.md` (`17-Schema DAG` + `Fatwa 123/2018` + `OBS Isolation` + `PG 17 MERGE ... RETURNING`).

| البند | جدول / ميزة `Fineract` | القرار | التنفيذ المعتمد في `PostgreSQL 17.12` | الشريحة |
| :--- | :--- | :---: | :--- | :---: |
| **`1A.1`** | `acc_gl_account` | **`ADAPT`** | جدول **`accounting.gl_accounts`** نقي فقهياً بـ **`9` حسابات `HEADER` + `231` حساب `DETAIL` ذرّي = `240` حساباً** (فصل `Murabaha 121xxx` / `Mutajara 125xxx` / `Tawarruq 126xxx` / `Installment Sales 129xxx`، و`Istishna 122xxx` / `Salam 127xxx`، و`Qardh 124100` / `Social Qardhul Hasan 124200` / `Rahn OBS 915100-925100` / `Rahn Ijarah Fee 521400`، و`Ijarah 131xxx` / `IMBT 132xxx` / `Multijasa 133xxx`، و`Waqf Cash 263100-263200`، و`203300/203400`، `221200/221300`، `611800/611900/611950`، `612300 Tanazul`، + 5 حسابات تشغيلية يومية `101200/157100/159200/294100/299200`!)، مع جدول المرجع **`accounting.gl_account_handbook`** (`240` صفاً) وجدول الترجمات المطبّع **`accounting.gl_account_translations`** (`en/ar/id` = `720` صفاً، إضافة أي لغة بلا `ALTER TABLE`)، وعرض **`accounting.v_gl_accounts_trilingual`**، وتزامن كامل مع `reporting.dim_gl_account` (`231`) و`bridge_account_taxonomy_map` (`176`). | `001` + `002` + `003` (`✅ LIVE`) |
| **`1A.2`** | `acc_gl_journal_entry` | **`ADAPT`** | جداول **`accounting.gl_ledgers`** (`BASE_0L` محايد + 5 دفاتر `EXT_*`) + **`accounting.gl_journal_batches`** + **`accounting.gl_journal_lines`**، مبالغ `BIGINT` موقّعة، منع `UPDATE/DELETE`، `CHECK (maker_id <> checker_id)`، توازن `RAK` لكل `(office_code, currency_code)`، **وجدارا `Fatwa 123/2018` وعزل `OFF_BS_ADMIN` (`POJK 17/2024 Pasal 17`)**. | `001` + `002` (`✅ LIVE`) |
| **`1A.3`** | `acc_gl_closure` | **`ADAPT`** | جدول **`accounting.gl_closures`** لكل `(office_code, closing_date)` فريد، حذف `is_deleted` الميت، مع `TRIGGER` يمنع أي قيد في فترة مقفلة ويمنع حذف أي إقفال أقدم من آخر إقفال للفرع. | `001` + `002` (`✅ LIVE`) |
| **`1A.4`** | `acc_gl_financial_activity_account` | **`ADAPT`** | جدول **`accounting.gl_financial_activity_accounts`** (`12` رابطاً مرجعياً نشطاً تشمل `RAK` و`Ta'zir` و`TBDSP` و`Zakat` و`Penitipan Emas` و`CKPN`). | `001` + `002` (`✅ LIVE`) |
| **`1A.5`** | `acc_accounting_rule` + `acc_rule_tags` | **`ADAPT`** | جدولان **`accounting.gl_accounting_rules`** + **`accounting.gl_accounting_rule_tags`** مع تفعيل `allow_multiple_debits/credits` وحارس `Fatwa 123/2018` و`DETAIL` فقط. | `002` (`✅ LIVE`) |
| **`1B.1`** | `acc_product_mapping` | **`ADAPT`** | جدول **`product_gl_mappings`** + **`product_gl_mapping_revisions`** مع شرط **`DPS Opini Syariah`** الإلزامي قبل تفعيل المنتج (`POJK 2/2024`) وحارس SQL يمنع ربط غرامة `Ta'zir` بأي حساب إيراد (`5xxx`) ويجبرها على `Dana Kebajikan (262100)`. | `product_factory` / وحدات `05–06` |
| **`1B.2`** | مصفوفات `Cash` vs `Accrual` (الـ 58 حالة) | **`ADAPT`** | تُعالج عقداً بعقد في الوحدتين `05` و`06` باستخدام `BASE_0L` المحايد + دفاتر `EXT_*` + `Laporan Rekonsiliasi` للربح النقدي. | وحدات `05–06` |
| **`1B.3`** | `acc_gl_journal_entry_annual_summary`, `m_journal_entry_aggregation_summary`, `m_journal_entry_aggregation_tracking` | **`SKIP`** | استبدال كامل للفوضى الثلاثية بـ **`Star Schema` نظيف داخل `reporting`** (`dim_reporting_frameworks`, `dim_date`, `dim_office` SCD2, `dim_gl_account` SCD2, `dim_reporting_framework_node` `ltree`, `bridge_account_taxonomy_map` بـ `EXCLUDE USING GIST` مُقسّم، `fact_gl_daily_balances` مُقسّم، ودالة `MERGE ... RETURNING merge_action()`). | `002` (`✅ LIVE`) |
| **`1B.4`** | `m_external_asset_owner_journal_entry_mapping`, `m_external_asset_owner_transfer_journal_entry_mapping` | **`DEFER`** | وضع الخطافات فقط الآن (`fund_pool_code` و`external_owner_id` داخل `accounting.gl_journal_lines`) وتأجيل جداول بيع/نقل المحافظ لمرحلة التصكيك لاحقاً. | خطاف في `001` |
| **`1C.1`** | محرك المخصصات (`m_provisioning_criteria`, `m_provisioning_criteria_definition`, `m_loanproduct_provisioning_mapping`, `m_provisioning_history`, `m_loanproduct_provisioning_entry`) | **`ADAPT`** | يُبنى بعد جداول عقود التمويل مع دعم مسارات متوازية لكل منتج (`PSAK 413` بلا خصم `TVM` + `OJK PPKA` / `IFRS 9` / `FAS 30`)، إصلاح خطأ `hashCode` والخطأ الإملائي `reseve_amount`، ومنع `recreate` بعد الترحيل، وعرض المخصص كـ `Contra-Asset` (`121900`). | بعد الوحدة `06` |
| **`1C.2`** | `m_deposit_product_term_and_preclosure`, `m_deposit_account_term_and_preclosure` | **`DEFER`** | نقلها لمكانها الوظيفي الصحيح في **الوحدة 05 (الودائع والتوفير)** مع إزالة الفائدة الجزائية الربوية (`pre_closure_penal_interest`) واستبدالها برسوم فعلية أو تسوية حصة الربح للفترة المكتملة فقط. | الوحدة `05` |

---

## الوحدة 02: `02_command_maker_checker_and_business_date` (84 جدولاً — مقسّمة `2A → 2E`)

### الجزء `2A`: الفروع، الموظفون، المستخدمون، الأدوار والصلاحيات (`12 / 84` جدولاً — **`✅ DECIDED`**)
**تاريخ الاعتماد:** 2026-12-25

| البند | جدول / مجموعة `Fineract` | القرار | التنفيذ المعتمد في `PostgreSQL 17.12` | الشريحة |
| :--- | :--- | :---: | :--- | :---: |
| **`2A.1`** | `m_office` | **`ADAPT`** | جدول **`ref_data.offices`** باستخدام **`extensions.ltree`** وهرمية **BSI Malang Raya** الحقيقية (`HO-00 → RO-VIII-SBY → AREA-MLG → KC-MLG-SOETTA → KCP-*`) متزامناً مع `reporting.dim_office`. | `004` |
| **`2A.2`** | `m_office_transaction` | **`SKIP`** | يُستبدل بالكامل في الوحدة `04` عبر **`cash_payment`** (`Cash in Transit 101200`) + قيود **`RAK (8xxx)`** المتوازنة داخل `accounting`. | الوحدة `04` |
| **`2A.3`** | `m_staff` + `m_staff_assignment_history` | **`ADAPT`** | جداول **`security_iam.staff`** + **`security_iam.staff_hr_lifecycle`** (`PROBATION_L1/L2`، الإجازة الإجبارية **`Cuti Wajib`** التي تجمّد الحساب تلقائياً) + **`security_iam.acting_delegations`** (الإنابة **`Plt/Pjs`** بـ `tstzrange` + `EXCLUDE USING GIST` غير قابلة للتوريث). | `004` |
| **`2A.4`** | `m_appuser` + `m_appuser_previous_password` + `m_password_validation_policy` | **`ADAPT` / `SKIP`** | **`security_iam.app_users`** مربوطاً بـ **`Supabase Auth / OIDC`** (مع `SKIP` لتخزين كلمات المرور وسياسات `regex` يدوياً)، وإغلاق ثغرة تعديل المستخدم لـ `staff_id` أو `username` بـ `TRIGGER` صارم. | `004` |
| **`2A.5`** | `m_role` + `m_permission` + `m_role_permission` + `m_appuser_role` | **`ADAPT`** | منظومة البحث الثالث الكاملة داخل `security_iam`: **`roles`** (**80 دوراً حقيقياً** عبر `Tier A → G` + `is_non_concurrent` لوحدة السبائك `BUL_UNIT` بموجب `POJK 17/2024 Pasal 23`) + **`role_handbook`** (`1:1` تعليمي) + **`role_translations`** (`en/id/my/ar`) + **`v_roles_encyclopedia`** + **`permissions`** مطوّرة بـ **`approval_eyes (2/4/6/8)`**, **`requires_dps_signoff`**, **`requires_independent_risk`**, **`requires_dual_custody`** + **`sod_conflict_rules`** (**26 قاعدة حظر صارمة** + `TRIGGER`) + **`user_permission_overrides`** (`DENY` يغلب `ALLOW`) + **حظر `ALL_FUNCTIONS` من تجاوز `4-Eyes` نهائياً!** | `004` |
| **`2A.6`** | `m_group_roles` | **`DEFER`** | يُؤجّل للوحدة `08` (`party`) ليُبنى كجدول **`party.party_relationships`** شامل لكل أدوار العملاء والأطراف (الكفيل `Kafil/Penjamin`، الشريك المتضامن، مالك الضمان، المستفيد الحقيقي `BO`، المورد، وأدوار المجموعات). | الوحدة `08` |

### الجزء `2B`: محرك الأوامر، `Maker-Checker`، تاريخ العمل، `Outbox` والتوثيق (`11 / 84` جدولاً — **`✅ DECIDED`**)
**تاريخ الاعتماد:** 2026-12-25

| البند | جدول / مجموعة `Fineract` | القرار | التنفيذ المعتمد في `PostgreSQL 17.12` | الشريحة |
| :--- | :--- | :---: | :--- | :---: |
| **`2B.1`** | `m_portfolio_command_source` + `m_command` | **`ADAPT`** | الإبقاء على مفهوم تسجيل كل أمر وتحديث حالة عبر الموافقة، لكن مع فصل الدمج المزدوج إلى **3 جداول نظيفة في `platform_ops`**: `idempotency_claims` (مفتاح حتى `255` + `request_sha256` + حفظ الاستجابة في نفس المعاملة)، `approval_tickets` (`$NAU` بلا تنفيذ مسبق، `version` + `CAS` ضد الموافقة المزدوجة، بوابات `2/4/6/8-Eyes + DPS`، وممنوع `DELETE`)، و`command_audit_log` (`$HIS` إلحاق فقط متسلسل بـ `SHA-256`). | `004` |
| **`2B.2`** | `m_business_date` | **`ADAPT`** | جدول **`ref_data.business_dates`** بدلالة واحدة موحّدة لـ `BUSINESS_DATE` و`COB_DATE` مع `epoch_no` وقفل `is_rolling_over` لمنع تداخل المعاملات أثناء `EOD`، بينما تبقى كل طوابع التدقيق التقنية دائماً بتوقيت `UTC TIMESTAMPTZ`. | `004` |
| **`2B.3`** | `m_external_event` + `m_external_event_configuration` | **`ADAPT`** | **`platform_ops.outbox_events`** مع قيد **`UNIQUE (idempotency_key)`** صارم و`JSONB` بدل `blob`، + **`platform_ops.outbox_event_config`**. | `004` |
| **`2B.4`** | `c_configuration` | **`ADAPT`** | **`ref_data.system_configurations`** بعمود `version` و`is_trap_door` وقيد `CHECK` يمنع `enable-same-maker-checker` في الإنتاج. | `004` |
| **`2B.5`** | `m_tenant_oidc_config`, `oauth_access_token`, `oauth_refresh_token`, `twofactor_access_token`, `twofactor_configuration` | **`SKIP`** | تُدار **المصادقة فقط** (كلمات المرور/OTP/MFA/SSO) عبر **`Supabase Auth / OIDC`** داخل نفس المشروع؛ أما **جميع الصلاحيات والـ `SoD` والموافقات (`4/6/8-Eyes + DPS`) فتبقى 100% داخل `PostgreSQL 17`**! | — |

### الجزء `2C`: البيانات المرجعية `ref_data` (`15 / 84` جدولاً — **`✅ DECIDED`**)
**تاريخ الاعتماد:** 2026-12-25 | **قاعدة عمر الإلزامية:** إضافة عمود **`jurisdiction_code`** (`ID / SA / MY / BH`) لتسهيل التدويل والتوسّع المستقبلي (أيام العمل: إندونيسيا الاثنين–الجمعة vs السعودية الأحد–الخميس؛ الأعياد حسب الدولة/المقاطعة ورؤية الهلال؛ الضرائب: `ID PPh 4(2)/PPN` vs `SA VAT 15%` vs `MY SST`؛ المدفوعات: `BI-FAST/QRIS` vs `SARIE/Mada` vs `DuitNow`؛ ترقيم الحسابات: `BSI 10-digit` vs `SA IBAN`).

| البند | جداول `Fineract` | القرار | التنفيذ المعتمد في `PostgreSQL 17.12` | الشريحة |
| :--- | :--- | :---: | :--- | :---: |
| **`2C.1`** | `m_currency`, `m_organisation_currency` | **`ADAPT`** | جدول واحد نظيف **`ref_data.currencies`** (`is_enabled`, ISO 4217 + `GOLD_G`, `minor_unit_exponent` بلا تكرار). | `004` |
| **`2C.2`** | `m_working_days`, `m_holiday`, `m_holiday_office` | **`ADAPT`** | **`ref_data.working_days`**, `holidays`, `holiday_offices` + **`calendars_hijri_gregorian`** مقيّدة بـ `jurisdiction_code`. | `004` |
| **`2C.3`** | `m_code`, `m_code_value` | **`ADAPT`** | **`ref_data.code_sets`**, **`code_values`** (مع ترجمة `i18n` و`jurisdiction_code` اختياري). | `004` |
| **`2C.4`** | `m_fund` | **`ADAPT`** | **`ref_data.funding_sources`** كمرجع خفيف يرتبط لاحقاً بـ `funding.investment_pools`. | `004` |
| **`2C.5`** | `m_payment_type`, `m_payment_detail` | **`ADAPT`** | **`ref_data.payment_methods`** (بـ `jurisdiction_code`) + **`cash_payment.payment_details`** (`channel_code`, `clearing_ref`). | `004` / الوحدة `04` |
| **`2C.6`** | `c_account_number_format` | **`ADAPT`** | **`ref_data.account_number_formats`** (بـ `jurisdiction_code`). | `004` |
| **`2C.7`** | `m_tax_component`, `m_tax_component_history`, `m_tax_group`, `m_tax_group_mappings` | **`ADAPT`** | **`ref_data.tax_components`**, `tax_component_rates` (`DATERANGE + EXCLUDE USING GIST`), `tax_groups`, `tax_group_mappings` (بـ `jurisdiction_code` ومرجع كود حساب نصّي للحفاظ على استقلال `accounting`). | `004` |

### الجزء `2D`: الرسوم، المؤشرات المرجعية، جداول التمويل المتسرّبة، ومكاتب الائتمان (`23 / 84` جدولاً — **`✅ DECIDED`**)
**تاريخ الاعتماد:** 2026-12-25 | **قاعدة عمر الإلزامية:** تعميم عمود **`jurisdiction_code`** (`ID / SA / MY / BH`) على جميع الجداول المرجعية والقابلة للتدويل.

| البند | جداول `Fineract` | القرار | التنفيذ المعتمد في `PostgreSQL 17.12` | الشريحة |
| :--- | :--- | :---: | :--- | :---: |
| **`2D.1`** | `m_charge` (`1`) | **`ADAPT`** | جدول **`product_factory.charge_definitions`** مقيّد بـ **`jurisdiction_code`**، مع عمود **`charge_sharia_kind`** وقيد صارم يوجّه غرامات **`Ta'zir`** الخيرية حصرياً إلى حساب بيت المال **`262100`** (`Dana Kebajikan`) — ويمنع قيدها كإيراد تجاري للبنك. | `005+` (`product_factory`) |
| **`2D.2`** | `m_rate`, `m_floating_rates`, `m_floating_rates_periods`, `m_product_loan_floating_rates`, `m_product_loan_rate`, `m_loan_rate` (`6`) | **`ADAPT` / `DEFER`** | **`ref_data.benchmark_rates`** + **`ref_data.benchmark_rate_periods`** مقيّدة بـ `jurisdiction_code` كمؤشرات تسعير مرجعية فقط (`BI-Rate / IndONIA / SAIBOR / KLIBOR` — يُحظر إعادة التسعير العائم على عقود **`Murabaha`** ثابتة الثمن!). وتُؤجّل جداول ربط المنتج/العقد (`m_product_loan_*`, `m_loan_rate`) للوحدة **`06`**. | `004` (المرجع) / الوحدة `06` (الربط) |
| **`2D.3`** | `m_loan_deferred_charge_balance`, `m_loan_installment_charge`, `m_loan_overdue_installment_charge`, `m_loan_tranche_charges`, `m_loan_tranche_disbursement_charge`, `m_loan_officer_assignment_history` (`6`) | **`DEFER`** | جداول تمويل فرعية متسرّبة داخل الوحدة `02`؛ تُنقل لمكانها الصحيح في **الوحدة `06`** (`financing`). | الوحدة `06` |
| **`2D.4`** | `m_product_mix`, `m_portfolio_account_associations` (`2`) | **`ADAPT` / `DEFER`** | `m_product_mix` → **`product_factory.product_mix_rules`** (توافق/تعارض المنتجات)؛ `m_portfolio_account_associations` → **`DEFER`** للوحدتين **`05–06`**. | `product_factory` / وحدات `05–06` |
| **`2D.5`** | `m_entity_relation`, `m_entity_to_entity_mapping` (`2`) | **`SKIP`** | علاقات `EAV` متعددة الأشكال غير محددة النوع (`untyped polymorphic`) تفتقر لسلامة `FK`؛ تُستبدل بمفاتيح أجنبية صريحة ومُعرّفة النوع. | — |
| **`2D.6`** | `m_creditbureau`, `m_organisation_creditbureau`, `m_creditbureau_configuration`, `m_creditbureau_token` (`4`) | **`ADAPT` / `SKIP`** | **`ref_data.credit_bureau_registry`** مقيّد بـ **`jurisdiction_code`** (`ID_OJK_SLIK / MY_BNM_CCRIS / SA_SIMAH / BH_BENEFIT`) مع `ADAPT` للإعدادات غير السرية من `m_creditbureau_configuration` كـ `JSONB` (يُحظر تخزين مفاتيح/أسرار API في DB!)؛ **`SKIP`** لـ `m_creditbureau_token` (تُدار عبر `Vault/env` وقت التشغيل). *(ملاحظة تدقيق كاربون: `m_creditbureau_loanproduct_mapping` يتبع الوحدة `06` وليس `02`!)* | `004` |
| **`2D.7`** | `m_provision_category`, `ref_loan_transaction_processing_strategy` (`2`) | **`ADAPT` / `DEFER`** | تُنقل للوحدة **`06`** (`PSAK 413` ECL / `POJK Kolektibilitas 1–5` وترتيب توزيع السداد الشرعي `Sharia Waterfall Order`). | الوحدة `06` |

### الجزء `2E`: المستندات، القوالب، الدفع، البنية القديمة، مؤشرات الفقر ورأس المال العامل (`23 / 84` جدولاً — **`✅ DECIDED`**)
**تاريخ الاعتماد:** 2026-12-25 | **بمراجعة ثنائية `Neon + Carbon` وتعديلات عمر الأربعة** (اكتمال `84 / 84` للوحدة `02`).

| البند | جداول `Fineract` | القرار | التنفيذ المعتمد في `PostgreSQL 17.12` | الشريحة |
| :--- | :--- | :---: | :--- | :---: |
| **`2E.1`** | `m_image` (`1`) | **`SKIP` / استبدال** | يُستبدل بـ **`doc_registry`** (`retention_policies`, `documents`, `document_access_log`): فهرس `WORM` خارجي (`S3 Object Lock Compliance Mode`، `s3_object_version_id`، `sha256_hex`، `rfc3161_timestamp_token`، `legal_hold`) بلا أي `BYTEA` في PostgreSQL، مع فصل `CLASS_KYC_PII` عن `CLASS_CONTRACT_AKAD` و`CLASS_FINANCIAL_ARCHIVE` لمنع تصادم حقوق محو الخصوصية (`UU PDP/PDPA/PDPL`) مع الحفظ الإلزامي لـ `10` سنوات! | `004` (`✅`) |
| **`2E.2`** | `m_template`, `m_templatemappers`, `m_template_m_templatemappers`, `m_field_configuration` (`4`) | **`ADAPT + DEFER`** | تُبنى في `product_factory` / `origination` (الوحدتين `06` و`09`) كقوالب **عقود إسلامية (`Akad`) ونماذج تنظيمية معيارية** مقيّدة بـ `jurisdiction_code`، مدعومةً بـ `JSON Schema` ومربوطة بـ **`DPS Opini Syariah`** ومخرجات `doc_registry`، مع برومت بحث عميق لاستخراج صياغات إندونيسيا وماليزيا والخليج (`docs/DEEP_RESEARCH_PROMPT_ISLAMIC_CONTRACTS_FORMS.md`). | وحدات `06` و`09` |
| **`2E.3`** | `c_external_service`, `c_external_service_properties`, `scheduled_email_configuration`, `scheduled_email_messages_outbound`, `interop_identifier` (`5`) | **`SKIP` / `ADAPT + DEFER`** | `c_external_service*` و`scheduled_email_configuration` (**`SKIP`**: تُحظر أسرار SMTP/S3/API داخل DB)؛ `scheduled_email_messages_outbound` (**`SKIP` / استبدال** بـ `platform_ops.outbox_events`)؛ **`interop_identifier`** (**`ADAPT + DEFER`** للوحدة **`05`**: جدول `funding`/`cash_payment.payment_proxy_aliases` لدليل **BI-FAST Proxy / DuitNow ID / SARIE Alias / Fawri+**). | `004` (`outbox`) / الوحدة `05` (`proxy`) |
| **`2E.4`** | `tenants`, `tenant_server_connections`, `timezones`, `c_cache`, `r_enum_value`, `rpt_sequence`, `m_trial_balance` (`7`) | **`SKIP` / `ADAPT`** | `tenants`, `tenant_server_connections` (**`SKIP`**: عناقيد `PG 17` سيادية مستقلة لكل دولة + `ref_data.legal_entities`، بلا كلمات مرور JDBC)؛ `timezones` (**`ADAPT`** → `ref_data.jurisdictions` + التحقق عبر `pg_timezone_names`)؛ `c_cache`, `r_enum_value`, `rpt_sequence` (**`SKIP`**: تُستبدل بمزايا PG 17 و`code_values` والترجمات المطبّعة)؛ `m_trial_balance` (**`SKIP`**: مُستبدَل في `002` بـ `reporting.fact_gl_daily_balances`). | `004` |
| **`2E.5`** | `ppi_likelihoods`, `ppi_likelihoods_ppi`, `ppi_scores` (`3`) + `m_wc_breach_configuration`, `m_wc_delinquency_configuration`, `m_wc_loan_period_payment_rate_change` (`3`) | **`ADAPT + DEFER`** | بناءً على توجيه عمر: **`ppi_*`** تُكيَّف لمحرك **الاقتصاد القياسي وتقييم الأثر الاجتماعي الإسلامي (`PPI + CIBEST + 8-Asnaf Mustahik`)** في `social_finance`/`reporting` (الوحدتين `08–09`) لتحليل تحوّل المستحق إلى مزكٍّ عبر Python/SPSS/Jamovi. و**`m_wc_*`** تُجرَّد من زيادات الفائدة الربوية (`payment_rate_change`) وتُكيَّف لمراقبة **رأس المال العامل** في التمويل الإنتاجي (`Modal Kerja`) ومشاريع الزكاة/الوقف الإنتاجي وحساب **زكاة الشركات (`Hawl/Nisab` — `AAOIFI FAS 39` / `BAZNAS`)** في الوحدة **`06`** + خطاف `social_finance`. | وحدات `06` و`08–09` |

### إصلاحات التدقيق الثنائي (`Neon + Carbon`) المطبّقة على `Slice 002` داخل `Slice 004`
1. **إغلاق ثغرة `Fatwa 123/2018` في الميزانية العمومية:** تحويل الفلتر في `accounting.fn_assert_gl_batch_balanced()` و`fn_validate_accounting_rule_tag()` من قائمة سوداء تخص P&L فقط إلى **قائمة تسوية بيضاء صارمة (`Settlement Whitelist`)** تمنع تحويل أموال `SOCIAL_BAITUL_MAAL` إلى حقوق الملكية (`431100`) أو الدائنين (`299100`) أو مخصصات التمويل التجاري (`121900`)، مع السماح بحسابات السيولة/المقاصة/`RAK`/`Wadiah` وسداد `252100` زكاة الشركات (`amount_minor > 0` مديناً فقط).
2. **إغلاق ثغرة ترحيل `INAU -> POSTED` في فترة مقفلة:** إعادة التحقق من `accounting.gl_closures` و`NOT a.disabled` عند انتقال `gl_journal_batches` من `INAU` إلى `POSTED`.
3. **إصلاح ترحيل الأرصدة عبر العطلات في `reporting.fn_refresh_fact_gl_daily_balances(p_date)`:** استخدام `DISTINCT ON (...) WHERE balance_date < p_date ORDER BY ..., balance_date DESC` بدلاً من `p_date - 1`.
4. **مزامنة الفروع وربط `accounting -> ref_data`:** توحيد هرمية **BSI Malang Raya** الحقيقية حول **`KC-MLG-SUPRAPTO`** (مع الحفاظ على `HO-00` و`KCP-MLG-SOETTA` و`KCP-MLG-PASAR-BESAR` و`KCP-MLG-DINOYO` + `HO-BULLION-01` + `HO-MY/SA/BH-00` = `15` مكتباً)، ومزامنة `reporting.dim_office`، وإضافة `FK` من `accounting` إلى `ref_data.offices` و`ref_data.currencies`.
5. **أمن `SoD` وتعدّد الحسابات والتزامن:** فرض **`26` قاعدة `SoD`** على **`staff_id`** (لا `user_id` وحده!) مع قفل **`SELECT ... FOR UPDATE`** على صف الموظف، وفترة **`cooling_off_days = 1095`** لـ `SOD-08`، وتماثل ثنائي الاتجاه لـ `ALLOW` المؤقت المقيّد (ضد منح النفس، سقف `30` يوماً، وحل أزواج `SoD` الفعلي) مع تفوّق `DENY` دائماً، وسلسلة تدقيق `SHA-256` مقسّمة بـ `audit_chain_heads` لمنع تفرّع السلسلة أو الاختناق العالمي، وتحويل `ref_data.business_dates` لصف ذرّي واحد لكل دولة (`last_completed_cob_date = current_business_date - 1`).

---

## الوحدة 03: `03_cob_batch_engine` (11 / 11 جدولاً — محرك إغلاق اليوم الليلي `COB`)

**تاريخ الاعتماد:** 2026-12-25 | **المرجع:** `02_neutral_ir_v2/.../03_cob_batch_engine/` + نقد كاربون `03_cob_batch_engine_carbon_critique.md`
**القاعدة التوثيقية:** كل جدول هنا يشرح صراحةً **أين وضعناه** و**لماذا احتفظنا به أو أعدنا تصميمه أو أهملناه**.

| المجموعة | جدول `Fineract` | القرار | أين وُضع في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`3A.1`** | `job` | **`ADAPT`** | **`platform_ops.batch_jobs`** | نحتاج قائمة بالوظائف الليلية للبنك (إغلاق التمويل، الودائع، السبائك/المحاسبة). لكننا أزلنا علم `currently_running` البدائي الذي يجمّد البنك للأبد لو انقطعت الكهرباء، واستبدلناه بـ **عقد إيجار زمني** (`lease_owner` + `lease_expires_at` + `heartbeat_at`). | `006` |
| **`3A.2`** | `job_parameters` | **`ADAPT`** | مُدمَج كعمود **`default_params JSONB`** داخل `batch_jobs` | بدلاً من جدول منفصل ينضم بـ `JOIN` لكل معامل، `JSONB` في PostgreSQL 17 أنظف وأسرع وأسهل قراءةً في Supabase. | `006` |
| **`3A.3`** | `job_run_history` | **`ADAPT`** | **`platform_ops.cob_run_executions`** | كل ليلة يُغلق فيها البنك يجب أن تبقى في سجل تاريخي **غير قابل للحذف** (`NO_AUDIT_ERASURE`) يوضح: متى بدأ، متى انتهى، كم حساباً عولج، وكم حساباً عُزل بسبب خطأ، ومربوطاً بـ `cob_business_date` و`epoch_no`. | `006` |
| **`3A.4`** | `scheduler_detail` | **`SKIP`** | مُستبدَل بإعدادات **`ref_data.system_configurations`** | في Fineract هو جدول بصف واحد يخدم مجدول Java القديم (`Quartz`) فقط؛ إبقاء إعدادات التشغيل في `system_configurations` يمنع تشتت الإعدادات ويخضعها لقواعد الحماية والإصدارات. | `004` |
| **`3B.1`** | `m_batch_business_steps` | **`ADAPT`** | **`platform_ops.cob_business_steps`** + **`cob_step_execution_log`** | نحتاج ترتيب خطوات الإغلاق الليلي (`1, 2, 3...`). لكن Fineract نسي منع تكرار الترتيب (`step_order`) مما يُسقط النظام، كما حشاها بخطوات فائدة ربوية! لذلك فرضنا **`UNIQUE (job_code, step_order)`** و**`UNIQUE (job_code, step_code)`** واستبدلناها بـ **`15` خطوة شرعية إسلامية نقية** + سجل `cob_step_execution_log` يمنع تنفيذ نفس الخطوة مرتين على نفس الحساب في نفس اليوم! | `006` |
| **`3B.2`** | `batch_custom_job_parameters` | **`SKIP`** | مُدمَج كعمود **`run_params JSONB`** داخل `cob_run_executions` | في Fineract يتضخم هذا الجدول لمئات آلاف الصفوف الميتة بلا تنظيف بسبب إطار Spring Batch؛ وضعه كعمود `run_params` داخل التشغيل نفسه يوفّر الجدول ويُحافظ على التاريخ منظّماً. | `006` |
| **`3C.1`** | `m_loan_account_locks` | **`ADAPT`** | **`platform_ops.cob_account_leases`** | نحتاج «مفتاح قفل» يمنع تعديل حساب بينما الإغلاق الليلي يحسب أرباحه. لكن قفل Fineract بلا وقت انتهاء، فلو انهار الخادم يُقفَل القرض **للأبد**! أضفنا: **`lease_expires_at`** (يفتح تلقائياً بعد انتهاء المهلة)، و**`fencing_token`** (رقم ختم يمنع موظفاً قديماً من شطب عمل موظف جديد)، و**`QUARANTINED_DLQ`** (غرفة عزل للحساب المعطوب بعد 3 محاولات فاشلة). | `006` |
| **`3C.2`** | `m_wc_loan_account_locks` | **`SKIP` (دمج)** | مُدمَج داخل **`platform_ops.cob_account_leases`** عبر `account_domain` | بدلاً من نسخ نفس جدول الأقفال 3 مرات (للقروض + لرأس المال العامل + للتوفير)، جدول واحد ذكي يحمل عمود `account_domain` (`FINANCING / WORKING_CAPITAL / FUNDING / BULLION / SOCIAL_FINANCE`) ويحمي البنك كله بنفس القاعدة! | `006` |
| **`3D.1`** | `m_report_mailing_job` | **`DEFER`** | مؤجَّل للوحدة **`09`** (عبر `platform_ops.outbox_events`) | إرسال التقارير بالبريد ميزة تقارير وليست نواة إغلاق يومي؛ وعند بنائها في الوحدة `09` ستعمل عبر `outbox_events` حتى لا تعطل قاعدة البيانات لو تعطّل خادم البريد. | الوحدة `09` |
| **`3D.2`** | `m_report_mailing_job_run_history` | **`DEFER`** | مؤجَّل للوحدة **`09`** | يتبع ميزة البريد المؤجَّلة للوحدة `09`. | الوحدة `09` |
| **`3D.3`** | `m_report_mailing_job_configuration` | **`SKIP`** | مُستبدَل بـ `Vault / env` خارج DB | كان يخزّن كلمات مرور البريد (SMTP/Gmail) داخل جدول قاعدة بيانات — وهذا خطر أمني كبير. | — |

> **ملاحظة عابرة للوحدات (بكل شفافية):** يعتمد Fineract في هذه الوحدة أيضاً على `m_savings_account_locks` (الوحدة `05`) وعمودَي `last_closed_business_date` في القروض ورأس المال العامل (الوحدة `06`). جدولنا الموحّد `cob_account_leases` يغطّي الودائع تلقائياً، وسنُهيّئ `last_closed_business_date` في الوحدتين `05–06` منذ يوم الصرف (`disbursement_date - 1`) لا `NULL` أبداً حتى لا تُضيع أي أيام محاسبية!
> **الترحيل الذرّي لتاريخ العمل:** بنينا أيضاً **`platform_ops.fn_rollover_business_date()`** الذي يرفض قلب الصفحة لليوم التالي طالما يوجد حساب قيد المعالجة أو معزول في `QUARANTINED_DLQ` أو رقم `epoch_no` قديم — مانعاً كارثة Fineract في القفز يومين للأمام!

---

## الوحدة 04: `04_teller_and_cash_management` (3 / 3 جداول — الخزينة والصرافين والنقد)

**تاريخ الاعتماد:** 2026-12-25 | **المرجع:** `02_neutral_ir_v2/.../04_teller_and_cash_management/schema.yaml` + التحقق المباشر من كود `Apache Fineract` الخام.
**إثبات سؤالي عمر التدقيقيين من الكود المصدري الخام (صفر تخمين):**
1. **`ON DELETE CASCADE` حقيقة 100% (وليس خطأ تدقيق):**
   - `fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml:8422-8427` يصرّح حرفياً في القيد `FK_m_teller_transactions_m_cashiers` بـ `onDelete="CASCADE" onUpdate="CASCADE"`.
   - `fineract-provider/src/main/java/org/apache/fineract/organisation/teller/service/TellerWritePlatformServiceJpaImpl.java:339-344`: الدالة `deleteCashierAllocation()` تنادي `this.cashierRepository.delete(cashier)` مباشرةً **بلا أي تحقق من وجود حركات نقدية!** (ولماذا لا ينتبه لها البعض؟ لأن قيود `acc_gl_journal_entry` لا تملك `FK` إلى `m_cashier_transactions`، وغالباً تُسحب صلاحية `DELETE_CASHIER` في الإنتاج.)
2. **حدسك حول `debit_account_id` و`credit_account_id` أصاب كبد الحقيقة (توافق رجعي):**
   - `fineract-branch/src/main/java/org/apache/fineract/organisation/teller/domain/Teller.java:53-59` يعرّف العمودين كـ `@ManyToOne` على `m_tellers`، لكن لا `fromJson()` ولا `TellerWritePlatformServiceJpaImpl.java:393-405` يقرأهما أو يعبّئهما (تحوّل الكود لاحقاً لاستخدام `CASH_AT_MAINVAULT` / `CASH_AT_TELLER`)، وتُركا في قاعدة البيانات حتى لا ينهار أي تطبيق أو تكامل قديم!

| المجموعة | جدول `Fineract` | القرار | أين وُضع في `PostgreSQL 17` (`cash_payment`) | لماذا هذا القرار؟ (السبب البنكي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`4A.1`** | `m_tellers` | **`ADAPT`** | **`cash_payment.branch_vaults_khazanah`** + **`cash_payment.teller_windows`** | Fineract لا يملك أصلاً جدول **خزينة الفرع (`Khazanah`) بمفتاحين**، وترك عمودَي `debit_account_id / credit_account_id` ميتين للتوافق الرجعي، وكرّر قيد `m_tellers_office_name_unq` في `0242`. فصلنا الخزينة (`custodian_a <> custodian_b`, `101100`, سقف نقدي) عن شباك الصراف (`single_txn_limit_minor`, `daily_drawer_limit_minor`, `valid_range` غير فارغ، وحالة `CLOSED` نهائية لا يُعاد فتحها). | `007` |
| **`4A.2`** | `m_cashiers` | **`ADAPT`** | **`cash_payment.cashier_shifts`** | في Fineract تُخزَّن أوقات الدوام كنصوص `' '` هشة، بلا منع تداخل دوامَين لنفس الشباك/الصراف، وبلا جرد فعلي أو فرق عجز/فائض، وبلا إشراف رباعي الأعين (`4-Eyes`). أعدنا بناءها بـ `TSTZRANGE` + `EXCLUDE USING GIST`، ومشرف فتح/إغلاق مختلف عن الصراف، و`variance_minor` محسوب تلقائياً، و`denomination_json` لفئات النقود، **وزناد عابر للـ `Schema` يزامن `security_iam.staff.has_open_cash_batch`** لإيقاف الندب `Plt` تلقائياً (`BATCH_LOCK`) طالما الشباك مفتوح! مع منع `DELETE` نهائياً (`NO_AUDIT_ERASURE`). | `007` |
| **`4A.3`** | `m_cashier_transactions` | **`ADAPT`** | **`cash_payment.cash_movements`** | أزلنا كارثة `ON DELETE CASCADE` نهائياً وجعلنا الجدول **إلحاق فقط (`Append-Only`: ممنوع `UPDATE/DELETE`)**. فرضنا `BIGINT > 0` (صفر `DECIMAL` عشوائي وصفر `FLOAT`)، و`idempotency_key UNIQUE` ضد الخصم المكرّر، وزناد `BEFORE INSERT` يقفل الوردية (`FOR UPDATE`) ويتحقق من: فتح الوردية، مطابقة العملة، كفاية الرصيد (`CASHIER_INSUFFICIENT_CASH`)، سقف الحركة الواحدة مع اشتراط موافقة مشرف مختلف (`TELLER_LIMIT_OVERRIDE_REQUIRED`)، وسقف الدرج اليومي (`DRAWER_LIMIT_EXCEEDED`). | `007` |
| **`2A.2` (مرحل)** | `m_office_transaction` | **`ADAPT` (استبدال)** | **`cash_payment.vault_cash_transfers_cit`** | لتنفيذ قرار الوحدة `02` (`2A.2`): بدلاً من تحويل عشوائي بين الفروع بلا تسلسل، نستخدم جدول نقل نقدي مصفّح (`Cash in Transit 101200`) بمفتاحَين عند الإرسال ومفتاحَين عند الاستلام، ومرجع تسوية فريد `rak_open_item_ref UNIQUE` يرتبط بدفتر `RAK (8xxx)`، مع منع التحويل من خزينة لنفسها ومنع `DELETE`. | `007` |

> **لماذا الوحدة 04 صغيرة (`3` جداول فقط)؟** لأن `Apache Fineract` ورث جذوره من **Mifos** (بنوك التمويل الأصغر بلا خزائن فروع ولا شركات نقل أموال `CIT` ولا جرد فئات عملات)؛ فأضاف لاحقاً وحدة `teller` بسيطة من 3 جداول فقط فوق القروض والمدخرات!

---

## الوحدة 05: `05_savings_and_term_deposits` (35 جدولاً — مقسّمة `5A` + `5B`، مع `1C.2` المؤجّل من الوحدة 01)

### الجزء `5A`: نواة الودائع والتوفير والرسوم والحجز والتحويلات (`14 / 35` جدولاً + `2C.5` + `2E.3` — **`✅ DECIDED`**)
**تاريخ الاعتماد:** 2026-12-26 | **المرجع:** `02_neutral_ir_v2/.../05_savings_and_term_deposits/{schema.yaml, algorithms.md, state_machine.md, contracts.md}` + البحث الرابع (`17-Schema DAG`، `PDS`، `PER/IRR`).

| البند | جدول `Fineract` | القرار | أين وُضع في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`5A.1`** | `m_savings_product` (`37`) | **`ADAPT`** | **`product_factory.deposit_products`** (`T2`) | حذف أعمدة الفائدة الربوية والسحب على المكشوف (`nominal_annual_interest_rate`, `allow_overdraft`, `overdraft_limit`, ...). دعم جميع **عقود الإيداع والاستثمار الإسلامية الـ 6**: `WADIAH_YAD_DHAMANAH` (`211100`)، `QARDH_DEPOSIT` (`211400`)، `MUDHARABAH_MUTLAQAH` (`311xxx` — `Dana Syirkah Temporer` ضمن **`funding.investment_pools` + `PDS`**)، `MUDHARABAH_MUQAYYADAH` (`Executing On-BS` / `Channeling Off-BS 911xxx`)، `WAKALAH_BIL_ISTITHMAR`، و`TAWARRUQ_COMMODITY_MURABAHA_DEPOSIT` (`213100`). تفعيل `PER/IRR` مقيّد بـ `ref_data.jurisdictions.per_irr_allowed` (`ID/BH` فقط، ممنوع في `MY/SA`)، واعتماد **`DPS_SC_MEM`** إلزامي (`POJK 2/2024`). | `009` |
| **`5A.2`** | `m_savings_product_charge` (`2`) | **`KEEP` / `ADAPT`** | **`product_factory.deposit_product_charges`** (`T2`) | ربط المنتج برسوم الخدمة الفعلية (`Ujrah`) فقط؛ وأي غرامة `Ta'zir` تُوجَّه قسراً إلى `262100 Dana Kebajikan` (`Fatwa 123/2018`). | `009` |
| **`5A.3`** | `m_savings_account` (`72`) | **`ADAPT`** | **`funding.deposit_accounts`** (`T4`) | تفكيك الخلط الرباعي: إزالة الـ 12 عموداً لسير العمل (يتولاها `approval_tickets` + `command_audit_log`)، وحذف السحب على المكشوف الربوي. إبقاء `version` للتزامن، وتهيئة `last_closed_business_date = activated_on - 1` (التزام الوحدة `03`)، والربط بـ `security_iam.restricted_accounts` (`VIP/PEP/Staff Salary`)، وحارس تنظيمي لحالة `ESCHEAT` (لا مصادرة آلية بلا إخطار قانوني). **كسر `FK` الدائري مع `m_client`** (`funding -> party` باتجاه واحد فقط!). وتأجيل `gsim_id` للوحدة **`08`**. | `009` |
| **`5A.4`** | `m_savings_account_charge` (`27`) | **`ADAPT`** | **`funding.deposit_account_charges`** (`T4`) | رسوم الحساب الفعلية، مع اشتراط `Maker-Checker` (`approval_tickets`) عند الإعفاء أو الشطب، وحارس `Fatwa 123/2018` للغرامات. | `009` |
| **`5A.5`** | `m_savings_account_charge_paid_by` (`4`) | **`KEEP`** | **`funding.deposit_charge_settlements`** (`T4`) | يثبت أي حركة مالية سددت أي رسم بدقة `BIGINT` كاملة. | `009` |
| **`5A.6`** | `m_savings_account_transaction` (`31`) | **`ADAPT`** | **`funding.deposit_transactions`** (`T4`) | إغلاق أخطر عيب في Fineract: منع إعادة كتابة التاريخ عبر `running_balance_derived` عند الإدخال بأثر رجعي! جدول **إلحاق فقط (`Append-Only`)** بـ `BIGINT` و`idempotency_key UNIQUE`. الإلغاء يتم بحركة عكسية **تنسخ قيود الأصل المخزّنة (`Mirror` — `EDGE_CASES #1`)** ولا يُسمح بعكس طرف واحد من تحويل زوجي (`SavingsTransferTransactionsCannotBeUndoneException`). | `009` |
| **`5A.7`** | `m_savings_account_transaction_tax_details` (`4`) | **`KEEP`** | **`funding.deposit_transaction_taxes`** (`T4`) | يربط كل حركة بضرائبها متعددة الدول (`ref_data.tax_components`: `ID_PPH4_2_DEPOSIT`, `SA_VAT`, `MY_SST`). | `009` |
| **`5A.8`** | `m_savings_officer_assignment_history` (`11`) | **`KEEP` / `ADAPT`** | **`funding.deposit_officer_history`** (`T4`) | سجل مسؤول الحساب بنطاق `DATERANGE` + `EXCLUDE USING GIST` يمنع تداخل مسؤولَين في نفس الفترة. | `009` |
| **`5A.9`** | `m_savings_account_locks` (`7`) | **`SKIP` (مدمج)** | مُدمَج في **`platform_ops.cob_account_leases`** (`Slice 006`) | تم توحيد أقفال `COB` بمفتاح مؤقت `TTL` و`fencing_token` و`QUARANTINED_DLQ` لكل مجالات البنك. | `006` (`✅`) |
| **`5A.10`** | `m_deposit_account_on_hold_transaction` (`11`) | **`ADAPT`** | **`funding.account_holds`** (`T4`) | توحيد **عمودَي الحجز المزدوجَين** في Fineract (`on_hold_funds_derived` + `total_savings_amount_on_hold`) في دفتر واحد إلحاقي (`HOLD / RELEASE / CAPTURE`) مع `hold_reason` (`COURT_ORDER`, `PPATK_FREEZE`, `COLLATERAL_CASH_LIEN`, `FINANCING_GUARANTOR`, `PENDING_PAYMENT`) وتحرير رباعي الأعين (`4-Eyes`). | `009` |
| **`5A.11` + `5A.14`** | `m_account_transfer_details` (`10`) + `m_account_transfer_transaction` (`16`) | **`ADAPT`** | **`funding.account_transfers`** (`T4`) | استبدال الأعمدة الفارغة المتناثرة (`from_loan/from_savings...`) بزوج واضح `(source_domain, source_account_id, dest_domain, dest_account_id)`، وفرض **`ORDER BY account_id FOR UPDATE`** (`lockInIdOrder` لمنع `Deadlocks` — `algorithms.md §8.1`) داخل معاملة ذرّية واحدة (إصلاح غياب `@Transactional` على `undo()` و`repayLoanWithTopup()` وعيب `floatValue()` في `refundByTransfer`!)، ومنع عكس طرف واحد منفرداً. | `009` |
| **`5A.12` + `5A.13`** | `m_account_transfer_standing_instructions` (`16`) + `..._history` (`6`) | **`KEEP` + `ADAPT`** | **`funding.standing_instructions`** + **`funding.standing_instruction_runs`** (`T4`) | الأوامر الدورية (`Autodebet`) مع `idempotency_key` لكل تاريخ استحقاق، **تثبيت نهاية الشهر (`Month-End Clamping`: 29–31 → 28/29 فبراير أو 30 أبريل)**، **وعزل فشل كل عميل (`Chunk Isolation`)** حتى لا يتوقف تحصيل البقية، وسجل إلحاقي غير قابل للتعديل. | `009` |
| **`2C.5` (مرحل)** | `m_payment_detail` | **`ADAPT`** | **`cash_payment.payment_details`** (`T4`) | تنفيذ بند الوحدة `02`: توثيق قناة الدفع والمرجع البنكي (`channel_code`, `clearing_ref`, `payment_method_code`). | `009` |
| **`2E.3` (مرحل)** | `interop_identifier` | **`ADAPT`** | **`cash_payment.payment_proxy_aliases`** (`T4`) | تنفيذ بند الوحدة `02`: دليل معرّفات الدفع الفوري متعددة الدول (`BI-FAST Proxy / DuitNow ID / SARIE Alias / Fawri+`). | `009` |
| **ملحوظة** | حقول السحب على المكشوف الربوي + `gsim_id` | **`SKIP` / `DEFER`** | — | **`SKIP`** تام للسحب على المكشوف بفائدة (`allow_overdraft`, `overdraft_limit`, `nominal_annual_interest_rate_overdraft`, `total_overdraft_interest_derived`) — البديل الشرعي منتج تمويل مستقل في الوحدة **`06`**. و**`DEFER`** لـ `gsim_id` (ادخار المجموعات) إلى الوحدة **`08`**. | — |

> **اعتماد ترتيب البناء النظيف:** لأن `funding.deposit_accounts` يشير إلى العميل (`party`)، سنستعرض **`5B`** أولاً (وفيه جداول `m_client*` الـ 11)، ثم نبني **`Slice 008` (`party`)**، وبعده **`Slice 009` (`product_factory` + `funding` + ملحقات `cash_payment`)** بلا أي مفتاح أجنبي دائري!

### الجزء `5B`: شرائح النسبة، الودائع لأجل (`1C.2`)، الادخار المخطط، والعملاء (`21 / 35` + `2` من `1C.2` — **`✅ DECIDED`**)
**تاريخ الاعتماد:** 2026-12-26 | **المرجع:** `02_neutral_ir_v2/.../05_savings_and_term_deposits/{schema.yaml, algorithms.md}` + `01_accounting_gl_and_product_mapping/schema.yaml` (`1C.2`) + `src/modules/parties/types.ts`.

| البند | جدول `Fineract` | القرار | أين وُضع في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`5B.1`** | `m_interest_rate_chart` (`6`) | **`ADAPT`** | **`product_factory.nisbah_tier_charts`** (`T2`) | استبدال جداول الفائدة الربوية بمصفوفة **شرائح `Nisbah` للمضاربة** (أو تسعير `Wakalah/Tawarruq` مقيّد بـ `akad_type`) بنطاق `DATERANGE` + `EXCLUDE USING GIST`. | `009` |
| **`5B.2`** | `m_interest_rate_slab` (`10`) | **`ADAPT`** | **`product_factory.nisbah_tier_slabs`** (`T2`) | مبالغ `BIGINT` ونسب صحيحة **`customer_nisbah_bps + bank_nisbah_bps = 10000`** (صفر `FLOAT`) ومنع تداخل الشرائح. | `009` |
| **`5B.3`** | `m_deposit_product_interest_rate_chart` (`2`) | **`ADAPT`** | ربط مع **`product_factory.deposit_products`** (`T2`) | ربط مباشر أو جدول ربط مع منتجات الودائع الشرعية. | `009` |
| **`5B.4` + `5B.5`** | `m_savings_account_interest_rate_chart` (`7`) + `..._slab` (`10`) | **`ADAPT`** | **`funding.deposit_account_nisbah_snapshots`** (`T4`) | لقطة مجمّدة للنسبة المتفق عليها وقت فتح حساب العميل حتى لا يتغيّر عقد العميل إذا عدّل البنك شرائح المنتجات لاحقاً. | `009` |
| **`5B.6`** | `m_savings_interest_incentives` (`8`) | **`ADAPT`** | **`product_factory.nisbah_incentive_rules`** (`T2`) | إصلاح خطأ Fineract الإملائي في اسم العمود (**`entiry_type`**)، وقصره على حوافز `Nisbah` أو `Hibah` تقديرية غير مشروطة حسب `akad_type`. | `009` |
| **`1C.2a`** | `m_deposit_product_term_and_preclosure` (`14`) | **`ADAPT`** | **`product_factory.term_deposit_rules`** (`T2`) | **حذف الفائدة الجزائية الربوية (`pre_closure_penal_interest`) نهائياً!** واستبدالها برسوم إدارية فعلية أو تعديل حصة الربح للفترة المكتملة فقط. | `009` |
| **`1C.2b`** | `m_deposit_account_term_and_preclosure` (`21`) | **`ADAPT`** | **`funding.term_deposit_details`** (`T4`) | يدعم التجديد التلقائي **`ARO_PRINCIPAL` / `ARO_PRINCIPAL_AND_PROFIT` / `NON_ARO`**، وربط تحويل الربح/الأصل بحساب آخر، بلا فائدة جزائية ربوية. | `009` |
| **`5B.7`** | `m_deposit_product_recurring_detail` (`5`) | **`ADAPT`** | **`product_factory.recurring_deposit_rules`** (`T2`) | قواعد منتجات الادخار الدوري/المخطط (**Tabungan Haji / Umrah / Pendidikan**). | `009` |
| **`5B.8`** | `m_deposit_account_recurring_detail` (`9`) | **`ADAPT`** | **`funding.recurring_deposit_details`** (`T4`) | إعدادات ومتأخرات الحساب الدوري بمبالغ `BIGINT`؛ مع إصلاح تناقض Fineract في حالة `reInvest` وعيب تجاهل قيمة العودة من `applyWithholdTaxForDepositAccounts`. | `009` |
| **`5B.9`** | `m_mandatory_savings_schedule` (`17`) | **`ADAPT`** | **`funding.recurring_deposit_schedules`** (`T4`) | جدول الأقساط الادخارية الشهرية لحسابات الحج والعمرة والتعليم. | `009` |
| **`5B.10`** | `m_client` (`48`) | **`ADAPT`** | **`party.parties`** + **`party.party_pii_vault`** + **`party.party_pii_access_audit`** (`T1`) | **كسر `FK` الدائري مع `m_savings_account`** (`party` بلا أي `FK` نحو `funding`). نقل ميزات `BSS` الشرعية المتفوّقة: `solvency_status` (**`SOLVENT / INSOLVENT_DISTRESSED`** لمنع `Ta'zir` على المُعسر!)، `party_roles` (`CUSTOMER/SUPPLIER/INVESTOR/GUARANTOR/STAFF/...`)، `single_obligor_limit_minor`، وعزل `PII` داخل **`party_pii_vault`** (`REVOKE ALL` + دالة تحقق `verify_party_mother_maiden_name()` مطابقةً لـ `Slice 004`). | **`008`** |
| **`5B.11`** | `m_client_non_person` (`7`) | **`ADAPT`** | **`party.party_corporate_profiles`** (`T1`) | ملف الشركات والمؤسسات (`NPWP/NIB/Akta`) + **`SupplierProfile`** + المستفيد الحقيقي **`beneficial_owners_json`** (`POJK 8/2023`). | **`008`** |
| **`5B.12`** | `m_client_identifier` (`15`) | **`ADAPT`** | **`party.party_identifiers`** (`T1`) | مستندات الهوية متعددة الدول (`ID_NIK_KTP`, `MY_MYKAD`, `SA_NATIONAL_ID`, `SA_IQAMA`, `BH_CPR`, `PASSPORT`) ببصمة `doc_number_sha256` فريدة تمنع ازدواج الهوية النشطة + رابط إلى `doc_registry.documents`. | **`008`** |
| **`5B.13`** | `m_client_address` (`5`) | **`ADAPT`** | **`party.party_addresses`** (`T1`) | عناوين العميل (`LEGAL_KTP / RESIDENTIAL_DOMISILI / OFFICE_BUSINESS / ...`) مع فهرس فريد للعنوان الأساسي النشط لكل نوع. | **`008`** |
| **`5B.14`** | `m_client_transfer_details` (`8`) | **`ADAPT`** | **`party.party_office_transfers`** (`T1`) | نقل العميل بين الفروع عبر `Maker-Checker` (`approval_tickets`)، مع منع التعامل الذاتي (`own_and_related_cif_ids`) وتحديث `home_office_code` و`home_org_path` تلقائياً عند `APPROVED_COMPLETED`. | **`008`** |
| **`5B.15` + `5B.16` + `5B.17`** | `m_client_charge` (`16`) + `..._paid_by` (`4`) + `m_client_transaction` (`18`) | **`ADAPT`** | **`party.party_fee_charges`** + **`party.party_charge_settlements`** + **`party.party_fee_transactions`** (`T1`) | رسوم مستوى العميل مع فصل `UJRAH_SERVICE` عن `TAZIR_CHARITY` (`262100` فقط + **حظر `Ta'zir` على `INSOLVENT_DISTRESSED`**!)، وحركات إلحاق فقط (`Append-Only`). | **`008`** |
| **`5B.18`** | `m_client_collateral_management` (`4`) | **`DEFER`** | **`collateral` (`T3`)** | يُبنى في الوحدة **`06`** بجانب `KJPP / HT-el / AYDA`. | الوحدة `06` |
| **`5B.19` + `5B.20`** | `m_client_attendance` (`4`) + `m_group_client` (`2`) | **`DEFER`** | الوحدة **`08`** | تتبع حضور وعضوية مجموعات التمويل الأصغر (`JLG`). | الوحدة `08` |
| **`5B.21`** | `oauth_client_details` (`11`) | **`SKIP`** | **`Supabase Auth / OIDC`** | نفس قرار `2B.5`: تُدار المصادقة خارج جداول البنك وتبقى الصلاحيات و`SoD` 100% داخل `PostgreSQL 17`. | — |

---

## ملاحظات معتمدة ومؤجلة للوحدة 02 (`security_iam` + `platform_ops` + الفروع)
- **البحث الثالث المعتمد (`Researches/Islamic Banking Governance and RBAC.md`):**
  - اعتماد **80 دوراً حقيقياً عبر 7 طبقات (`Tier A → Tier G`)** بدلاً من 17 دوراً.
  - اعتماد **الفصل العمودي (`1:1`)** بين جدول التشغيل الخفيف **`security_iam.roles`** وجدول الدليل التثقيفي الموسّع **`security_iam.role_handbook`** (`title_en/id/my/ar`، القسم، حدود المسموح/الممنوع، المرجعية القانونية `POJK/BNM/SAMA`، ومبرر `SoD Rationale`).
  - اعتماد **26 قاعدة حظر صارمة لتضارب المصالح (`Hard SoD Conflict Matrix`)**، ووحدة السبائك غير القابلة للجمع (`POJK 17/2024 Pasal 23`).
  - اعتماد **فترة التجربة المبنية على HR (`PROBATION_L1 / L2`) + الإجازة الإجبارية المتصلة (`Cuti Wajib`) + الإنابة المؤقتة (`Plt/Pjs` بـ `tstzrange`)** + **`DENY` يغلب `ALLOW`**.
  - اعتماد **خزنة `PII` المعزولة** مع `SECURITY BARRIER + SECURITY INVOKER` ودالة تحقق `TRUE/FALSE` مسجّلة لـ **`Nama Ibu Kandung`**.
  - تفعيل سياسات **`RESTRICTIVE + PERMISSIVE RLS`** (مع تغليف `(SELECT current_setting(...))` لـ `InitPlan Caching` واستخدام `SET LOCAL` مع `Supavisor :6543`) بعد فحص صلاحيات `CREATE ROLE / pg_maintain` على Supabase المُدارة.
