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
| **06** | `06_loan_and_progressive_loan_engine` | 77 | **`✅ SEALED & LIVE (Slices 010 + 010b + 011 + 012)`** |
| **07** | `07_shares_and_member_equity` | 9 | **`✅ SEALED & LIVE (Slice 013 — treasury)`** |
| **08** | `08_clients_groups_jlg_and_collections` | 14 | **`✅ SEALED & LIVE (Slice 015 — party; BMT meetings DEFER)`** |
| **09** | `09_bulkimport_surveys_campaigns_reports` | 28 | **`✅ SEALED & LIVE (Slices 014 + 015 — 280/280 100% CLOSED!)`** |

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

## الوحدة 06: `06_loan_and_progressive_loan_engine` (77 جدولاً — مقسّمة `6A → 6D`)

### القواعد الفقهية والمعمارية الحاكمة للوحدة 06 (بتوجيه وتصويب عمر — قابلة للمراجعة والعكس في الجولات اللاحقة)

1. **التصنيف الفقهي الثلاثي لمحلّ العقد (`Contract Subject-Matter Taxonomy`):**
   - **(أ) عقود الأعيان والأصول:** `Murabaha`، `Mutajara`، `Tawarruq`، `Salam`، `Istishna`، و`Rahn` (العين المرهونة).
   - **(ب) عقود المنافع والخدمات:** `Ijarah`، `IMBT`، `Ijarah Multijasa`، `Wakalah`، `Ju'alah`.
   - **(ج) عقود الذمم والأشخاص والتوثيقات:** `Kafalah`، `Hawalah`، `Qardh`، `Ibra'`.
   - تُراجع أركان وشروط الاستيفاء وطبيعة التبادلات لكل عقد على **المذاهب الأربعة** وفتاوى الهيئات التنظيمية (`DSN-MUI / AAOIFI / BNM / SAMA`) كـ «عقود بسيطة» أولاً قبل تركيب العقود المركّبة.
2. **دورة الحياة الكونية ذات المراحل الأربع لكل عقد (`4-Stage Universal Contract Lifecycle`):**
   - **المرحلة 1 — ما قبل العقد: النقاش والالتماس والتواعد (`Pre-Contract / Wa'd`)** في **`origination` (`T3`)**: نمذجة **الوعد (`Wa'd`) والمواعدة (`Muwa'adah`) ككيان مستقل من الدرجة الأولى** (يشابه العقد في هيكله ويختلف عنه في الإلزام المذهبي والأثر المحاسبي `Off-Balance` فلا ينقل ملكية).
   - **المرحلة 2 — السعي واستيفاء شروط وأركان العقد (`Preconditions / S'ay`)** في **`trade_asset` + `collateral` (`T3`)** **بحسب طبيعة كل عقد (بلا تعميم خاطئ!)**:
     - **`Murabaha`**: يشترط شراء البنك للأصل وقبضه (`Qabdh` أو وكالة الشراء بمهلة `15` يوماً `OJK`) مبنياً على التماس المرحلة 1 قبل إبرام عقد البيع.
     - **`Salam` (علاقة معكوسة!)**: بيع موصوف في الذمة غير موجود حالياً، فشرطه الإلزامي عند الإبرام هو **دفع/قبض رأس المال (`Ra'sul Mal`) كاملاً** وليس وجود الأصل مسبقاً!
     - **`Istishna`**: التزام تصنيع/إنشاء أصل موصوف غير موجود حالياً مع دفعات مرنة حسب مراحل الإنجاز.
     - **`Ijarah / IMBT`**: ثبوت ملكية البنك للأصل أو المنفعة قبل التأجير، مع وعد منفصل بالتمليك (`Wa'd`) في `IMBT`.
   - **المرحلة 3 — إبرام العقد الحيّ وتنفيذه (`Live Contract Execution`)** في **`financing` (`T4`)**: لا يتحوّل العقد إلى `ACTIVE` إلا بعد استيفاء شروط مرحلته الخاصة.
   - **المرحلة 4 — ما بعد العقد (`Post-Contract`)**: الاستيفاء التام، الإلغاء/الإقالة (`Iqalah`)، الإبراء الاختياري (`Ibra'`)، تفعيل وعد التمليك (`IMBT`)، تنفيذ الضمانات (`collateral`)، أو الشطب والتحصيل اللاحق.
3. **دقة المصطلح المحاسبي للشركات (`Dana Kebajikan`):** حساب الغرامات الخيرية `262100` يُسمّى حصراً **`صندوق الأموال الخيرية (Dana Kebajikan)`** وفق `PSAK 401` و`Fatwa 123/2018` (فهو حساب خيري منفصل داخل شركة بنكية لا خزانة دولة).
4. **بوابة البناء للوحدة `06`:** بعد إتمام شرح `6B → 6D` وتسجيل قراراتها، يُستدعى **`Neon (Extra High) + Carbon (High)`** معاً لتصميم وتدقيق شرائح SQL للوحدة `06` (`Slices 010–012`) مع الإبقاء على قابلية المراجعة والعكس لاحقاً.
5. **بوابة «العلم التام بالبَدَلَين» كخطوة أولى موحّدة (`Universal Counter-Values Specification`):** كل عقد معاوضة يبدأ أولاً بجدول موحّد يصف **البَدَلَين** وصفاً تاماً نافياً للجهالة والغرر (المقابل/الثمن + المبيع/المنفعة/المصنوع)، ثم يُحدِّد نوع العقد تلقائياً شرط المرحلة الثانية (`BUY_AND_POSSESS_FIRST` للمرابحة، `MANUFACTURE_TO_SPEC` للاستصناع، `PAY_CAPITAL_UPFRONT_FOR_FUTURE_DELIVERY` للسلم، `OWN_ASSET_OR_USUFRUCT_FIRST` للإجارة).
6. **الفصل القاطع بين «محرك التسعير والعائد الفعّال المحاسبي» وبين «تركيب الدَّين القانوني على العميل»:** تُبقي القاعدة على حاسبة تسعير قبل كتابة العقد (`Pre-Contract Pricing`: ثابت أو فعّال/أنويتاس) + حاسبة اعتراف محاسبي ومقارنة تحليلية (`Effective Margin Recognition / Shadow Yield Analytics` وفق `PSAK 402` و`AAOIFI`) مع **منع مطلق** لأن يغيّر هذا الحساب أو يركّب الدَّين القانوني الثابت على العميل بعد التوقيع (`Zero Legal Debt Compounding`).
7. **قابلية تعدد أوضاع شلال السداد حسب الدولة والبنك والاتفاق:** تدعم القاعدة كلاً من الوضع الأفقي (`HORIZONTAL`) والعمودي (`VERTICAL`) وقواعد الدفع المسبق كإعدادات بيانات مقيّدة بـ `(jurisdiction_code, product_id, contract_id)` وباعتماد `DPS_SC_MEM`، مع إصلاح أخطاء Fineract الثلاثة في التنفيذ.

### الجزء `6A`: نواة منتجات التمويل، العقد الحيّ، الصرف، الجداول والحركات (`19 / 77` جدولاً — **`✅ DECIDED`**)

**تاريخ الاعتماد:** 2026-12-26 | **المرجع:** `02_neutral_ir_v2/.../06_loan_and_progressive_loan_engine/{schema.yaml, state_machine.md, algorithms.md, enums.yaml}` + نقد كاربون `U03_r01_06_loan_progressive_carbon_critique.md` (`162` استشهاداً موثّقاً).

| البند | جدول `Fineract` | القرار | أين يُبنى في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`6A.1`** | `m_product_loan` (`94`) | **`ADAPT`** | **`product_factory.financing_products`** (`T2`) | تفكيك الجدول الضخم (`94` عموداً مع خطأَين إملائيَّين `allow_variabe_installments` و`allow_partial_period_interest_calcualtion`) إلى رأس منتج نظيف مرتبط بـ `jurisdiction_code` وبفصل فقهي صارم للعقود الـ `11` (`MURABAHA`, `MUTAJARA`, `TAWARRUQ`, `ISTISHNA`, `SALAM`, `IJARAH`, `IMBT`, `IJARAH_MULTIJASA`, `MUSYARAKAH_MMQ`, `MUDHARABAH_FINANCING`, `QARDH`) + بوابة **`DPS_SC_MEM`** + حظر الفائدة العائمة على المرابحة + ربط `Contract_Corpus`. | `011` |
| **`6A.2`** | `m_product_loan_charge` (`2`) | **`ADAPT`** | **`product_factory.financing_product_charges`** (`T2`) | ربط المنتج برسوم `charge_definitions` مع حارس صارم يوجّه غرامة `Ta'zir` حصراً إلى **`صندوق الأموال الخيرية (Dana Kebajikan — 262100)`**، ويقيّد `Ta'widh` بالتكلفة الفعلية المباشرة المثبتة فقط. | `011` |
| **`6A.3`** | `m_product_loan_configurable_attributes` (`10`) | **`ADAPT`** | **`product_factory.financing_product_overrides`** (`T2`) | تحديد أي شروط يحق للفرع (`AO/RM`) تعديلها وأيها مقفول على مستوى المركز الرئيسي مع منع فتح الثوابت الشرعية أبداً. | `011` |
| **`6A.4`** | `m_product_loan_guarantee_details` (`5`) | **`ADAPT`** | **`product_factory.financing_product_collateral_rules`** (`T2`) | دعم نسب التغطية بالضمان (`LTV / FTV`) وهامش الجدية (`Hamish Jiddiyyah`) والضمان النقدي المجمد (`funding.account_holds`) مع التفريق الشرعي الدقيق بين هامش الجدية كأمانة مستردة وبين العربون. | `011` |
| **`6A.5`** | `m_product_loan_recalculation_details` (`19`) | **`SKIP` / `ADAPT`** | `early_settlement_policy` ضمن `product_factory` (`T2`) | **`SKIP` كامل للفائدة المركّبة على المتأخرات** (خط أحمر شرعي قاطع)؛ **`ADAPT`** جزئي لاستبدال التسوية المبكرة بسياسة الإبراء الاختياري (`IBRA_DISCRETIONARY`) وقصر المراجعة الدورية على الإجارة طويلة الأجل أو المشاركة (`MMQ`). | `011` |
| **`6A.6`** | `m_product_loan_variable_installment_config` (`4`) | **`KEEP` / `ADAPT`** | **`product_factory.financing_schedule_policies`** (`T2`) | دعم الأقساط الموسمية والمتغيرة (`Balloon / Step-Up / Seasonal`) المفيدة لتمويل المزارعين والمقاولين والتجارة الموسمية. | `011` |
| **`6A.7`** | `m_product_loan_variations_borrower_cycle` (`8`) | **`ADAPT`** | **`product_factory.financing_customer_tier_rules`** (`T2`) | سلّم تدرج الثقة للعميل المتكرر (`KUR Syariah / Mikro`) بـ `ENUM` واضح بدل التكويد الرقمي الغامض. | `011` |
| **`6A.8`** | `m_creditbureau_loanproduct_mapping` (`7`) | **`KEEP` / `ADAPT`** | **`product_factory.product_credit_bureau_rules`** (`T2`) | إلزامية فحص مكاتب الائتمان (`SLIK OJK / CCRIS / SIMAH`) مرتبطاً بـ `ref_data.credit_bureau_registry` مع منع التخطي الآلي عند تعطل الخادم إلا باستثناء `4-Eyes`. | `011` |
| **`6A.9`** | `m_interest_incentives` (`8`) | **`ADAPT`** | **`product_factory.financing_pricing_incentives`** (`T2`) | إصلاح خطأ Fineract الإملائي (`entiry_type -> entity_type`)، وفصله عن جداول فوائد الودائع وتحويله لخصومات هامش/أجرة مشروطة. | `011` |
| **`6A.10`** | `m_loan` (`155`) | **`ADAPT`** | تفكيك إلى 4 طبقات: **`origination.financing_applications` + `origination.contract_promises` (`Wa'd`) (`T3`)** + **`trade_asset.*` (`T3`)** + **`financing.contracts` (`T4`)** + جداول التخصيص الفقهي `1:1` (`T4`) | تفكيك جدول الوحش (`155` عموداً + `17` مفتاحاً أجنبياً + خطأ `interest_recalcualated_on`) لتطبيق المراحل الأربع وحماية نقاء كل عقد (المرابحة تشترط `Qabdh`/وكالة `15` يوماً، السلم يشترط دفع `Ra'sul Mal` كاملاً لا وجود الأصل، والاستصناع تصنيع مستقبلي). | `010` + `011` |
| **`6A.11`** | `m_loan_approved_amount_history` (`8`) | **`KEEP` / `ADAPT`** | **`origination.application_limit_history`** (`T3`) | سجل إلحاقي (`Append-Only`) لتعديلات اللجنة على السقف المعتمد مرتبطاً بـ `approval_tickets`. | `010` |
| **`6A.12`** | `m_loan_disbursement_detail` (`7`) | **`ADAPT`** | **`financing.contract_disbursement_tranches`** (`T4`) | الصرف على مراحل (`Multi-Tranche`) للاستصناع والمشاركة المتناقصة (`MMQ`) والتمويل الاستثماري مع إثبات نسبة الإنجاز ومستند `doc_registry` قبل تحرير كل دفعة. | `011` |
| **`6A.13`** | `m_loan_status_change_history` (`8`) | **`KEEP` / `ADAPT`** | **`financing.contract_status_history`** (`T4`) | سجل إلحاقي غير قابل للتعديل أو الحذف لكل انتقال حالة مع `business_date` وإصلاح اسم القيد (`FK_oan_...`). | `011` |
| **`6A.14` + `6A.15`** | `m_loan_repayment_schedule` (`42`) + `m_loan_repayment_schedule_history` (`17`) | **`ADAPT`** | **`financing.schedule_versions`** + **`financing.repayment_schedules`** (`T4`) | دمج الجدول وتاريخه في نسخ مجمدة (`Immutable Snapshots`) بمبالغ `BIGINT`. **تنبيه `U03` رقم 2:** لا تُنشأ نسخة `V + 1` إلا عند إعادة الجدولة أو إعادة التشغيل بأثر رجعي (`Backdated Replay`) وليس مع كل سداد عادي تفادياً لتضخم $O(M^2)$. | `011` |
| **`6A.16`** | `m_loan_transaction` (`30`) | **`ADAPT`** | **`financing.contract_transactions`** (`T4`) | سجل إلحاقي (`Append-Only`) بـ `BIGINT` و`idempotency_key UNIQUE`؛ الإلغاء بحركة عكسية صريحة مع `UNIQUE (reverses_tx_id)` لمنع العكس المزدوج (إغلاق ثغرة `U03`). | `011` |
| **`6A.17`** | `m_loan_transaction_relation` (`9`) | **`KEEP` / `ADAPT`** | **`financing.transaction_relations`** (`T4`) | روابط سببية إلحاقية بين الحركات (`REVERSAL`, `CHARGEBACK`, `IBRA_REBATE`, `RECOVERY_AFTER_WRITEOFF`, `FEE_ADJUSTMENT`) مع `CHECK (from_tx_id <> to_tx_id)`. | `011` |
| **`6A.18`** | `m_loan_transaction_repayment_schedule_mapping` (`8`) | **`KEEP` / `ADAPT`** | **`financing.transaction_installment_allocations`** (`T4`) | دفتر توزيع السداد على مستوى كل قسط (`BIGINT`, `Append-Only`) مع **تنبيه `U03` رقم 3:** منع القيم السالبة في تخصيص الأصل (`principal_minor >= 0`) وفصل الاستردادات كحركات مستقلة. | `011` |
| **`6A.19`** | `m_repayment_with_post_dated_checks` (`9`) | **`ADAPT`** | **`financing.post_dated_instruments`** (`T4`) | دعم الشيكات المؤجلة و`Bilyet Giro Mundur` مع إصلاح العيوب الثلاثة: إزالة `ON DELETE CASCADE` الخطير (`RESTRICT`)، توحيد المبلغ لـ `BIGINT` بدل `decimal(20,5)`، وتصحيح الفرادة إلى `UNIQUE (issuing_bank_code, drawer_account_no, instrument_no)`. | `011` |
| **`2D.2` (مرحل)** | `m_product_loan_floating_rates`, `m_product_loan_rate`, `m_loan_rate` | **`ADAPT`** | ربط مع `ref_data.benchmark_rates` (`T2/T4`) | حارس SQL قاطع يمنع الربط العائم على عقود `MURABAHA` و`SALAM` و`ISTISHNA` و`QARDH`؛ يُسمح به فقط لمراجعة أجرة الإجارة الدورية أو كمرجع تسعير أولي قبل التوقيع. | `011` |
| **`2D.3` (جزئي)** | `m_loan_officer_assignment_history`, `m_loan_tranche_charges`, `m_loan_tranche_disbursement_charge` | **`ADAPT`** | `financing.contract_officer_history` (`DATERANGE + GIST`) + رسوم الدفعات (`T4`) | منع تداخل مسؤولَين للعقد في نفس الفترة وربط رسوم الصرف المرحلي بكل دفعة. | `011` |
| **`2E.2` (مرحل)** | `m_template*`, `m_field_configuration` | **`ADAPT`** | ربط `Contract_Corpus` (`34` قالباً / `38` بنداً ثلاثي اللغة) مع `doc_registry` | عند تفعيل العقد يُولَّد مستند `Akad` الموقّع ويُؤرشف بـ `SHA-256` غير قابل للتعديل. | `010` + `011` |
| **`5B.18` (مرحل)** | `m_client_collateral_management` (`4`) | **`ADAPT`** | **`collateral`** (`T3`: `KJPP / LPA / HT-el / Fidusia / AYDA`) | بناء إدارة الضمانات وتقييمها وربطها بالعقد في أول شريحة من الوحدة `06`. | `010` |

---

### الجزء `6B`: محرك `Progressive`، شلالات السداد، الدخل المؤجّل، الرسوم وإعادة الجدولة (`19 / 77` جدولاً + `3` بنود مرحّلة — **`✅ DECIDED`**)

**تاريخ الاعتماد:** 2026-12-27 | **المرجع:** `02_neutral_ir_v2/.../06_loan_and_progressive_loan_engine/{schema.yaml, algorithms.md}` + نقد كاربون `U03_r01_06_loan_progressive_carbon_critique.md`.

| البند | جدول `Fineract` | القرار | أين يُبنى في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`6B.1`** | `m_loan_progressive_model` (`7`) | **`SKIP`** | مصدر حقيقة واحد (`contract_transactions` + `repayment_schedules`) | منع انفصام الحقيقة (`Split-Brain`) الناتج عن تخزين نسخة ثانية ككتلة نص `JSON` مكرّرة تتضارب مع جدول الأقساط عند القراءة أو التعديل. | — |
| **`6B.2`** | `m_loan_recalculation_details` (`18`) | **`SKIP` / `ADAPT`** | محرك تسعير قبل العقد + `Shadow Yield` تحليلي + `early_settlement_policy` (`T2/T4`) | **`SKIP` كامل للفائدة المركّبة القانونية**؛ **`ADAPT`** لإبقاء حاسبة التسعير قبل التوقيع وتحليل العائد الفعّال المحاسبي (`PSAK 402` / `AAOIFI`) مع الإبراء الاختياري (`IBRA_DISCRETIONARY`) ومراجعة أجرة الإجارة/`MMQ` فقط (صفر تركيب دين بعد التوقيع). | `011` |
| **`6B.3`** | `m_loan_interest_recalculation_additional_details` (`4`) | **`SKIP`** | — | جدول مساعد صرف لآلية الفائدة المركّبة اليومية الملغاة في `6B.2`. | — |
| **`6B.4` + `6B.6`** | `m_loan_payment_allocation_rule` (`9`) + `m_loan_credit_allocation_rule` (`9`) | **`ADAPT`** | **`financing.contract_allocation_rules`** (`T4`) | دعم كلا الوضعين **`HORIZONTAL` و`VERTICAL`** كإعداد بيانات لكل عقد مقيّد بـ `jurisdiction_code` وباعتماد `DPS_SC_MEM`، مع عمود `direction` (`PAYMENT_WATERFALL` / `CREDIT_REVERSAL_WATERFALL`). | `011` |
| **`6B.5` + `6B.7`** | `m_loan_product_payment_allocation_rule` (`9`) + `m_loan_product_credit_allocation_rule` (`9`) | **`ADAPT`** | **`product_factory.financing_allocation_rules`** (`T2`) | القالب الافتراضي لشلالَي السداد والاسترداد على مستوى المنتج قبل نسخه/تخصيصه للعقد. | `011` |
| **`2D.7` (جزئي)** | `ref_loan_transaction_processing_strategy` | **`ADAPT`** | كتالوج استراتيجيات الشلال الشرعي ضمن `product_factory` (`T2`) | استبدال أسماء استراتيجيات Fineract الكلاسيكية (`HeavensFamily`, `RBI`, `Creocore`) باستراتيجيات شرعية واضحة مقيّدة بالدولة والبنك. | `011` |
| **`6B.8`** | `m_loan_amortization_allocation_mapping` (`11`) | **`ADAPT`** | **`financing.deferred_item_amortizations`** (`T4`) | سجل إلحاقي (`Append-Only`، `BIGINT`) يربط كل قيد إطفاء يومي/شهري ببنده المؤجّل الأصلي. | `011` |
| **`6B.9` + `6B.10` + `2D.3`** | `m_loan_buy_down_fee_balance` (`15`) + `m_loan_capitalized_income_balance` (`15`) + `m_loan_deferred_charge_balance` | **`ADAPT`** | **`financing.deferred_items`** (`T4`) | توحيد الجداول الثلاثة (بما فيها نصف المبني في `Fineract`). يُقتصر على **تأجيل الاعتراف المحاسبي (`PSAK 402/413`)** لا رسملة الرسوم فوق أصل القرض لتوليد فائدة! **تحفظا `U03` #1 و#3:** زناد يمنع `CASH_BASED` من إنشاء بنود مؤجّلة + فصل تتبّع الاسترداد (`clawback_minor`) حتى لا تُكسر قيود `>= 0`. | `011` |
| **`6B.11` + `2D.3`** | `m_loan_charge` (`35`) + `m_loan_installment_charge` + `m_loan_overdue_installment_charge` | **`ADAPT`** | **`financing.contract_charges`** (`T4`) | نقل تفوّق `BSS` (`solvency_verified` يمنع `Ta'zir` على `INSOLVENT_DISTRESSED`، وتوجيه `Ta'zir` حصراً لحساب **`صندوق الأموال الخيرية (Dana Kebajikan — 262100)`**، واشتراط مستند `doc_registry` للتكلفة الفعلية في `Ta'widh`) مع دمج ربط القسط عبر `target_installment_no`. | `011` |
| **`6B.12`** | `m_loan_charge_paid_by` (`5`) | **`KEEP` / `ADAPT`** | **`financing.contract_charge_settlements`** (`T4`) | توثيق إلحاقي (`Append-Only`، `BIGINT`) يثبت أي حركة سددت أي رسم وعلى أي قسط. | `011` |
| **`6B.13`** | `m_loan_charge_tax_details` (`4`) | **`KEEP` / `ADAPT`** | **`financing.contract_charge_taxes`** (`T4`) | تفصيل الضرائب متعددة الدول مربوطاً بـ `ref_data.tax_components` (`ID PPN`, `SA VAT`, `MY SST`). | `011` |
| **`6B.14`** | `m_loan_term_variations` (`14`) | **`ADAPT`** | **`financing.contract_term_modifications`** (`T4`) | سجل إلحاقي لكل تعديل شروط مربوط بـ `approval_tickets` مع حارس شرعي يمنع زيادة `total_sale_price_minor` في المرابحة. | `011` |
| **`6B.15` + `6B.16`** | `m_loan_reage_parameter` (`12`) + `m_loan_reamortization_parameter` (`8`) | **`ADAPT`** | **`financing.restructuring_parameters`** (`T4`) | توحيد المعاملات عبر `restructuring_kind` مع **إضافة `FK` المفقود على `tx_id`** وتطبيق `DSN-MUI 48/2005` (صفر هامش إضافي على المرابحة). | `011` |
| **`6B.17`** | `m_loan_reschedule_request` (`14`) | **`ADAPT`** | **`financing.restructuring_requests`** (`T4`) | طلب إعادة الهيكلة الرسمي (`Restrukturisasi`) مربوط بـ `approval_tickets` (`4/6-Eyes`) ومبررات `POJK 40/2019` وفتاوى `DSN-MUI 47/48/49/2005`. | `011` |
| **`6B.18`** | `m_loan_reschedule_request_term_variations_mapping` (`3`) | **`KEEP` / `ADAPT`** | **`financing.restructuring_request_modifications`** (`T4`) | ربط طلب إعادة الهيكلة بالتعديلات الفردية الناتجة عنه. | `011` |
| **`6B.19`** | `m_loan_topup` (`5`) | **`ADAPT`** | **`financing.contract_refinancing_links`** (`T4`) | **منع قاطع لقلب الدين (`Qalb al-Dayn`)**: يُقصر الرابط حصراً على التحويل/الاستحواذ الشرعي (`Takeover / Pengalihan Hutang` — `DSN-MUI 31/2002`) أو عقد جديد مستقل بأصل حقيقي جديد (`49/2005`). | `011` |

---

### الجزء `6C`: التعثر و`Kolektibilitas`، بيع المحافظ (`fineract-investor`)، قنوات الوساطة، و`GLIM/GSIM` (`18 / 77` جدولاً + `1C.1` و`2D.7` — **`✅ DECIDED`**)

**تاريخ الاعتماد:** 2026-12-27 | **المرجع:** `02_neutral_ir_v2/.../06_loan_and_progressive_loan_engine/{schema.yaml, algorithms.md}` + نقد كاربون `U03_r01_06_loan_progressive_carbon_critique.md`.

| البند | جدول `Fineract` | القرار | أين يُبنى في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`6C.1` + `6C.2` + `6C.3`** | `m_delinquency_bucket` (`8`) + `m_delinquency_bucket_mappings` (`8`) + `m_delinquency_range` (`9`) | **`ADAPT`** | **`product_factory.delinquency_buckets` / `delinquency_ranges` / `delinquency_bucket_ranges`** (`T2`) | مقيّدة بـ `jurisdiction_code` مع `INT4RANGE + EXCLUDE USING GIST` لمنع تداخل الأيام؛ تدعم `POJK 40/2019 Kolektibilitas 1–5` و`BNM` و`SAMA` و`AAOIFI` وتزيل تسرّب `WORKING_CAPITAL` غير المسموح به على `m_loan`. | `012` |
| **`6C.4`** | `m_loan_arrears_aging` (`7`) | **`ADAPT`** | **`financing.contract_arrears_snapshots`** (`T4`) | لقطة متأخرات بمبالغ `BIGINT` وعلاقة حفظ صارمة (`total = principal + margin_or_ujrah + fee + tawidh + tazir`) لإصلاح عيب `U03 B.4.1` (ضياع تفصيل المكونات عند `CHARGEBACK`). | `012` |
| **`6C.5`** | `m_loan_delinquency_action` (`9`) | **`ADAPT`** | **`financing.delinquency_pauses`** (`T4`) | تجميد/استئناف عدّاد التعثر (`PAUSE / RESUME` مثل إمهال الكوارث و`OJK Relief`) مربوطاً بـ `approval_tickets` ومستند رسمي من `doc_registry` ونطاق `DATERANGE` غير متداخل. | `012` |
| **`6C.6`** | `m_loan_delinquency_tag_history` (`10`) | **`KEEP` / `ADAPT`** | **`financing.delinquency_tag_history`** (`T4`) | سجل إلحاقي (`Append-Only`) لحركة انتقال العقود بين درجات التعثر (`Transition Matrix / Migration Rate`) الضروري لاقتصاد قياسي وحساب **`PD`** في `PSAK 413`. | `012` |
| **`6C.7`** | `m_loan_installment_delinquency_tag` (`13`) | **`ADAPT`** | **`financing.installment_delinquency_tags`** (`T4`) | تصنيف التعثر على مستوى القسط الفردي مع توحيد قاعدة أيام السماح (`grace_days`) بين العقد والقسط (إصلاح تضارب `U03 B.4.1`). | `012` |
| **`1C.1` + `2D.7` (مرحّلان)** | `m_provisioning_*` + `m_provision_category` | **`ADAPT`** | **`financing.provisioning_runs`** + **`financing.provisioning_entries`** (`T4`) | محرك مخصصات متوازٍ متعدد المعايير (`PSAK 413 ECL` بلا خصم `TVM` + `OJK PPKA` + `AAOIFI FAS 30`) كـ `Contra-Asset 121900`، وإصلاح الخطأ الإملائي `reseve_amount` وخطأ أسبقية `AND/OR` في `UpdateNpaTasklet`. | `012` |
| **`6C.8` → `6C.14`** | `m_external_asset_owner` (`6`), `..._loan_attribute` (`8`), `..._snapshot` (`7`), `..._product_configurable_attributes` (`8`), `..._transfer` (`17`), `..._transfer_details` (`12`), `..._transfer_loan_mapping` (`7`) | **`DEFER`** | مؤجَّلة إلى **`treasury` (`T4`)** لمرحلة الصكوك والتصكيك (اتساقاً مع `1B.4`) | إبقاء الخطافات جاهزة في `accounting.gl_journal_lines` الآن. وعند تصميمها لاحقاً داخل `treasury` يجب: تحويل `purchase_price_ratio` إلى `NUMERIC` (بدل `VARCHAR(50)` الحر)، إصلاح `FK` المكرّر على `loan_id` والمفقود على `transfer_details`، و**حظر بيع الدَّين بخصم (`Bai' al-Dayn`)** على الذمم النقدية المحضة (يُسمح فقط بـ `Sukuk` المدعومة بأصول، أو الحوالة بالقيمة الاسمية `ratio = 1.00`، أو `Joint Financing / Channeling`). | لاحقاً (`treasury`) |
| **`6C.15` + `6C.16`** | `m_loan_originator` (`10`) + `m_loan_originator_mapping` (`7`) | **`ADAPT`** | **`origination.origination_channels`** + **`origination.application_channel_links`** (`T3`) | **ربط مباشر بتدفق المرابحة:** يرتبط الشريك/المعرض/المطوّر بـ `party.parties` كـ **`SUPPLIER / CHANNEL_PARTNER`** ويتصل بـ **`trade_asset`** حتى يُصدر البنك أمر شراء (`PO`) لنفس الشريك بعد الموافقة على الطلب لشراء البضاعة وقبضها (`Qabdh`)! كما يُغلق تسريب `REQUIRES_NEW` وانهيار حذف الوسيط `HTTP 500`. | `010` |
| **`6C.17` + `6C.18`** | `glim_accounts` (`8`) + `gsim_accounts` (`8`) | **`DEFER`** | مؤجَّلة للوحدة **`08`** بجانب `m_group` | توحيدها مع مجموعات التمويل الأصغر (`Tanggung Renteng` مُكيَّفاً شرعياً كـ **كفالة متبادلة `Kafalah`**)، مع إصلاح نوع `application_id` من `decimal(19,6)` إلى **`BIGINT`**. | الوحدة `08` |

---

### الجزء `6D`: تمويل رأس المال العامل والإنذار المبكر (`m_wc_loan*`: `21 / 77` جدولاً + `2E.5` — **`✅ DECIDED`**)

**تاريخ الاعتماد:** 2026-12-27 | **المرجع:** `02_neutral_ir_v2/.../06_loan_and_progressive_loan_engine/schema.yaml` (`total=77, covered=77, missing=0, extra=0`) + نقد كاربون `U03` و`03_cob`.

| البند | جداول `Fineract` | القرار | أين يُبنى في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`6D.1`–`6D.3`, `6D.6`–`6D.8`, `6D.10`, `6D.12`–`6D.16`, `6D.18`–`6D.20`** (`15` جدولاً) | `m_wc_loan`, `m_wc_loan_amortization_model`, `m_wc_loan_balance`, `m_wc_loan_charge`, `m_wc_loan_charge_paid_by`, `m_wc_loan_delinquency_action`, `m_wc_loan_disbursement_detail`, `m_wc_loan_originator_mapping`, `m_wc_loan_payment_allocation_rule`, `m_wc_loan_product`, `m_wc_loan_product_configurable_attributes`, `m_wc_loan_product_payment_allocation_rule`, `m_wc_loan_transaction`, `m_wc_loan_transaction_allocation`, `m_wc_loan_transaction_relation` | **`SKIP` / `MERGE`** | دمج في نواة `6A–6C` الموحّدة + امتداد **`financing.working_capital_terms` (`1:1`, `T4`)** | رفض «النسخ واللصق» الكسول الذي سبّب انقسام أقفال `COB` وانهيار `HTTP 500` عند حذف الوسيط وأخطاء `FK` المزدوجة في `m_wc_loan` وانعدام `FK` في `m_wc_loan_charge`. **شرعياً:** **`SKIP` تام لـ `Discount Fee` الربوي** وكتلة `JSON` (`Split-Brain`)؛ وتُبنى صيغ `Modal Kerja Syariah` (`PRKS / Murabaha Trade Line / Wakalah` — `DSN-MUI 30/2002`) مع خطاف زكاة الشركات **`2E.5` (`Hawl/Nisab`, `AAOIFI FAS 39`)**. | `011` / `012` |
| **`6D.4`, `6D.5`, `6D.9`, `6D.11`, `6D.17`, `6D.21` + `2E.5`** (`6` جداول + `2E.5`) | `m_wc_near_breach` (`5`), `m_wc_loan_breach_schedule` (`17`), `m_wc_loan_delinquency_range_schedule` (`18`), `m_wc_loan_breach_action` (`14`), `m_wc_loan_near_breach_action` (`11`), `m_wc_loan_range_delinquency_tag` (`12`) + `m_wc_breach_configuration` / `m_wc_delinquency_configuration` (`SKIP` لـ `m_wc_loan_period_payment_rate_change`) | **`ADAPT`** | **`product_factory.covenant_breach_rules` (`T2`)** + **`financing.covenant_monitoring_schedules` & `covenant_breach_events` (`T4`)** | توظيف القيمة المضافة الحقيقية: نظام الإنذار المبكر والعهود المالية (`EWS`: `HEALTHY → NEAR_BREACH → BREACH → CURED / WAIVED`) لمراقبة التدفق النقدي والمبيعات بلا أي زيادة ربوية في السعر! | `010` + `012` |

### ملخّص تدقيق الـ 6 أعين (`Neon + Carbon`: `f5f61f50`) المُدمَج في `Slice 010`
- **إصلاحات `008` و`009`:** توسيع `party.parties.party_roles` لإضافة `'CHANNEL_PARTNER'`, `'APPRAISER_KJPP'`, `'NOTARIS_PPAT'`؛ إضافة سياسة `AS RESTRICTIVE DENY OFFICE` المفقودة على `funding.deposit_accounts` (ومطابقة `staff_id` لمنع الالتفاف بحساب ثانٍ للموظف)؛ وإضافة عمودَي `T4 -> T3` الهابطَين (`linked_wad_id`, `linked_collateral_lien_id`) وخيار `'HAMISH_JIDDIYYAH'` على `funding.account_holds` (**صفر `FK` صاعد من `T3` نحو `T4`**!).
- **حماية الـ `DAG` و`RLS`:** `T3.1 collateral <- T3.2 origination <- T3.3 trade_asset`؛ `GRANT USAGE` على الـ 3 schemas الجديدة؛ دوال `SECURITY DEFINER` منطقية (`BOOLEAN`) لفحص `DPS_SC_MEM`، `DENY OFFICE`، `own_and_related_cif_ids` (`UUID[]`)، `doc_registry`، و`approval_tickets` تحت `FORCE RLS`؛ ورؤية متعددة الفروع لـ `origination_channels` عبر `coverage_org_path`.
- **الحراس الشرعية والتنظيمية:** إضافة التصنيف الرابع `SHIRKAH_PARTICIPATORY`؛ حظر `GOLD_G` على عقود المرابحة/السلم/الاستصناع/التورق (`QARDH` فقط!)؛ قانون اللغة الإندونيسي (`UU 24/2009 Pasal 31`) على القوالب؛ التحقق الفعلي من دور `DPS_SC_MEM` النشط (لا مجرّد `staff_id IS NOT NULL`!)؛ جدار منع `Bai' al-'Inah` (`supplier_party_id <> applicant_party_id`) وفحص توثيق المورّد؛ حظر المواعدة الثنائية الملزمة في البيوع؛ سقف `OJK 15` يوماً للوكالة؛ `Rp 5B = 500_000_000_000` وحدة صغرى لتقييم `KJPP`؛ واستثناء `INT4RANGE + GIST` على مستوى `bucket_id` لا `jurisdiction_code`.

---

### قائمة الترقيات المعمارية والفقهية المعلّقة على البحث العميق (قبل بناء `Slices 011–012`)

**بتوجيه عمر (2026-12-27 / 2026-12-28):** تُستكمل هذه الترقيات فور استعراض البحث العميق المُسلَّم في **`Researches/temp_Multi-Madhhab Sharia Policy Engine.txt`** (`113.5 KB`) وملاحظات **`Carbon Fiqh Muamalat Scholar`**:
1. **`ref_data.shariah_policy_rules` (`T0`):** محرك سياسات شرعية مقيّد بـ `(jurisdiction_code, madhhab_rule_set, rule_code)` يستبدل الحظر الفقهي الجامد داخل SQL في المسائل الخلافية (`Bai' al-'Inah`, `Bai' al-Dayn`, `Deferred Gold DSN-MUI 77/2010`, `Tawarruq`, **`Kafalah bil Ujrah`** [محظور بأجر عند الجمهور و`OIC` و`AAOIFI SS 5` مع اقتصاره على التكلفة الفعلية فقط مقابل إجازة `ID_DSN_MUI 11/2000` و`MY_BNM`], `Urbun`, `Wa'd Mulzim`, `Ibra'`, و**`Fudhuli`** [`Hanafi/Maliki MAWQUF` مقابل `Shafi'i Al-Jadid BATIL`]).
2. **`ref_data.sharia_asset_classifications` (`T0`):** تصنيف ثنائي الطبقة للأموال الربوية (**منصوصة:** الأصناف الستة بالنص مقابل **معلولة:** علة `Thamaniyyah` مرتبطة بجدول العملات `ref_data.currencies` مع قابلية ربط العملات الرقمية كإعداد فقهي قابل للتغيير، وعلة `Tu'm / Kayl / Wazn` مرتبطة بالأطعمة والسلع مع تمييز `MITHLI / QIMI` لإطلاق **`SHARIA_RIBAWI_ALERT`** آلياً عند إنشاء أي عقد بيع/مرابحة!) + قواعد الزكاة (**`is_zakatable`**, `nisab_reference`, `hawl_required`, وحساب **الحول الشمسي باليوم الدقيق وتقريب `CEIL` — الاحتياط لحق الفقراء**: `CEIL(base × 25/1000 × actual_fiscal_days / lunar_year_days)` مثلاً `2.5% × 365.25 / 354 = 2.579449152542373% ≈ 258 bps` وليس `257.75 bps` المقربة تنازلياً! مع إبقاء `AAOIFI_CONVENTION` كخيار مقارنة تدقيقي اختياري فقط وفصل أسهم المتاجرة عن أسهم القنية!).
3. **نموذج العدسات الأربع (`4-Lens Status Model`):** فصل الحكم **`الشرعي` (`صحيح / موقوف / فاسد / باطل`)** عن **`القانوني`** و**`المالي/المحاسبي`** و**`الإداري`**، مع تقييد انتقالات `sharia_validity_status` بـ `madhhab_rule_set` (مثال: المذهب الشافعي الجديد يمنع انتقال `MAWQUF -> SAHIH` في `Fudhuli` ويوجهه مباشرة إلى `BATIL`!).
4. **آلة الحالات الحتمية لتحوّل الصفة الحكمية (`ref_data.sharia_capacity_transitions` — الوضع الماهي مقابل الوضع الحكمي):** جدول انتقالات FSM حتمي لكل `akad_type` يمنع القفز فوق الأطوار الشرعية (`Wadiah → Hamish Jiddiyyah [Amanah] → Down Payment [Thaman] → ...` و`Supplier → Bank Qabdh [Dhaman Window] → ...`) مع **تحديد دقيق للحالة النهائية حسب كل عقد**: `Murabaha/Istishna/Qardh` → دَين نقدي؛ `Salam` → دَين عيني في الذمة؛ `Ijarah/IMBT` → عين مملوكة للبنك + أجرة؛ `Mudharabah/Musyarakah` → رأس مال أمانة (لا ينقلب دَيناً مضموناً أبداً إلا بثبوت التعدّي أو التفريط!).
5. **`ref_data.geo_admin_units` (`T0`, `ltree`):** شجرة جغرافية قياسية (`ISO 3166-2` + إندونيسيا `BPS/Kemendagri Kode Wilayah: Provinsi → Kota/Kab → Kecamatan → Kelurahan`) مفصولة تماماً عن شجرة فروع البنك (`HO → RO → AREA → KC → KCP`) لخدمة تقييم العقار والخرائط الاقتصادية مستقبلاً.
6. **تعميم صفات الأدوار الخارجية (`Jurisdiction-Neutral Functional party_roles`):** استبدال الأسماء المحلية (`NOTARIS_PPAT`, `APPRAISER_KJPP`) بصفات وظيفية عامة (`LEGAL_NOTARY`, `INDEPENDENT_APPRAISER`, `CHANNEL_PARTNER`, `COMMERCIAL_SUPPLIER`, `GOVERNMENT_REGULATOR`) مع ترجمة المسمى المحلي لكل دولة في `ref_data.code_values`.
7. **أولوية الزكاة عند الإفلاس عبر العزل الائتماني (`Ring-Fenced Custodial Trust` بدل "أسهم الزكاة"):** توثيق قرار عدم استخدام أسهم ملكية للأصناف الثمانية (لأن الأسهم في القانون التجاري آخر من يأخذ عند الإفلاس!)؛ بل تحقيق الأولوية المطلقة للزكاة عبر **عزلها كأمانة مستقلة (`261xxx` / `social_finance`) خارج تفليسة البنك (`Boedel Pailit`)** ومنفصلة عن `262100 Dana Kebajikan`، مع جدول أوزان وتوزيع `8-Asnaf` بخوارزمية هاملتون (`Largest-Remainder`).

#### خلاصة البحث الخامس المُستوعَب بالكامل (`Researches/temp_Multi-Madhhab Sharia Policy Engine.txt`, 113.5 KB) + تنقيحاتنا الـ 4 لـ `Slice 010b`

**اكتشافات تنظيمية حاسمة (ديسمبر 2026):**
1. **`DSN-MUI Fatwa 153/2022` (24 يونيو 2022):** حوّلت الإبراء (`Ibra'`) عند السداد المبكر للمرابحة في إندونيسيا من *اختياري* (`23/2002`) إلى **إلزامي قانونياً** للعقود القديمة والجديدة (`remaining_receivable - (qimah_haliyyah - paid_installments)`)، مما يوجب حفظ **`qimah_haliyyah`** و**`qimah_ismiyyah`** عند الإبرام — بينما يُبقيه `AAOIFI SS 8` اختيارياً غير مشروط (وهذا يؤكد حتمية `DATERANGE + EXCLUDE USING GIST` الزمني).
2. **`POJK 8/2025` (نافذ أبريل 2026، ناسخاً `POJK 35/2017`):** خفض سقف الدخل غير الحلال للأسهم الشرعية في إندونيسيا من `10%` إلى **`5%`** وتخفيض تدريجي لسقف الدين الربوي من `45%` إلى `33%` على 10 سنوات؛ وتعليق **`AAOIFI SS 62` (الصكوك)** في نوفمبر 2025 مما يوجب حفظ علمَي توافق مزدوجين قبل/بعد `SS 62`.
3. **إندونيسيا (`38` مقاطعة) وفخ اختلاف أكواد `Kemendagri` مقابل `BPS` مقابل `OJK SLIK`:** الكود `3171` يعني **جاكرتا الوسطى** في `Kemendagri/NIK`، و**جاكرتا الجنوبية** في `BPS Wilkerstat`، بينما يقابله **`0391`** في `OJK SLIK` (ومدينة مالانغ `35.73` مقابل **`1293`** في `SLIK`!). لذا نعتمد جدول ربط (`geo_external_code_mappings`) بأكواد نصّية `TEXT` (لحفظ الأصفار البادئة في ماليزيا و`SLIK`) + دعم **`SA SPL`** العنوان الوطني المختصر `8` خانات و**`BH iGA Block`** وإلغاء `BH-16`.
4. **القيد الشرعي الثلاثي (`Sharia Triple-Entry`):** ربط بوابة الترحيل المحاسبي (`accounting.gl_journal_batches`) بسجل التحولات الحكمية (`juristic_lifecycle_events`: `Milkiyyah + Yad Amanah/Dhaman + Legal Instrument UUID`) حتى يستحيل قيد ذمة المرابحة أو نقل ملكية `IMBT` قبل إثبات `BANK_QABDH_INVENTORY` أو عقد `Hibah / Bay'` المستقل!

**تنقيحات نقدية على DDL البحث قبل البناء:**
1. تطبيق معادلة عمر الدقيقة للزكاة الشمسية بتقريب **`CEIL` (الاحتياط لحق الفقراء)** كقاعدة رئيسية، مع إبقاء `0.025775` (`AAOIFI SS 35`) كعمود مقارنة تدقيقي اختياري فقط.
2. تحويل `nominal_amount NUMERIC(20,4)` في `tracked_economic_units` إلى **`nominal_amount_minor BIGINT`** التزاماً بقانوننا الصارم (صفر `FLOAT` و`BIGINT` موحّد).
3. إثراء `sharia_asset_classifications` بعلم **`is_textual_nass BOOLEAN`** (منصوصة مقابل معلولة) و**`fungibility_kind ('MITHLI','QIMI')`** وربط `ref_data.currencies` (+ قابلية تبديل العملات الرقمية) لإطلاق **`SHARIA_RIBAWI_ALERT`** آلياً.
4. تمديد جداولنا القائمة (`ref_data.offices` + `party.party_addresses`) دون تكرارها بـ `bank_org_units` أو `party_structured_addresses`، ووضع الوحدات الحية (`tracked_economic_units` و`juristic_lifecycle_events`) في **`T3/T4`** (`trade_asset / financing`) للحفاظ على طهارة `T0 ref_data`.

**حالة التنفيذ على `Supabase` (مُعتمَدة ومُختبَرة مباشرةً — `2026-12-28`):**
- **`✅ SEALED & LIVE` — `Slice 010b`** (`010b_sharia_policy_engine_triple_entry_geo_and_market_intel.sql`) + **`Schema #18: market_intel` (`T0.5`)** مُطبّقة بالكامل ومُتحقّق منها عبر `010b_verify` (`10 / 10 PASS`).
- **`✅ SEALED & LIVE` — `Slice 011`** (`011_t4_financing_core_and_address_geo_sync.sql`): **`31` جدولاً جديداً** (`origination.credit_bureau_checks` + **`30` جدولاً في نواة `T4 financing`** للعقود الـ 11 النقية فقهياً) + مزامنة العناوين التلقائية الصارمة لـ 4 دول (`ID/MY/SA/BH`) + `31` قاعدة سياسات شرعية تكميلية (`90` حكماً في المجموع) (`12 / 12 PASS`).
- **`✅ SEALED & LIVE` — `Slice 012` (خاتمة الوحدة `06`: `77 / 77` جدولاً من Fineract مُغلَقة 100%!)** (`012_t4_delinquency_provisioning_and_ews.sql`): **`8` جداول جديدة في `T4 financing` (`30 → 38`)** (`delinquency_pauses`, `contract_arrears_snapshots`, `delinquency_tag_history`, `installment_delinquency_tags`, `provisioning_runs`, `provisioning_entries`, `covenant_monitoring_schedules`, `covenant_breach_events`) + `4` دوال نقية/مقفولة (`fn_trg_get_max_eligible_collateral_minor`, `fn_kol_rank`, `fn_resolve_contract_contra_asset_gl`, `fn_compute_provision_amount_minor`) + عرضا `reporting` بـ `WITH (security_invoker = true)` (`v_financing_delinquency_transition_matrix`, `v_financing_multi_gaap_provisioning`). مُتحقّق منها بتدقيق **6 أعين (`Neon + Carbon`)** عبر `012_verify` (**`10 / 10 Adversarial PASS + Positive CLOSED_EARLY_IBRA + CLEAN_ROLLBACK_OK`**) مع **صفر انتكاسات عبر `002–012` (`100 / 100 PASS` across `11 / 11` suites)**!
- **إجمالي القاعدة الحية الآن:** **`18` مخططاً (`schemas`)** / **`211` جدولاً فعلياً (`BASE TABLE`)** (`ref_data: 39`, **`financing: 38`**, `product_factory: 23`, `funding: 16`, `reporting: 16`, `security_iam: 15`, `platform_ops: 12`, `accounting: 10`, `party: 10`, `origination: 8`, `cash_payment: 7`, `trade_asset: 6`, `collateral: 4`, `market_intel: 4`, `doc_registry: 3` + `3` مخططات محجوزة فقط: `bullion`, `social_finance`, `treasury`).
- **حارس النظافة (`POST_CHECK`):** `staff=0 | parties=0 | contracts=0 | snapshots=0 | pauses=0 | prov_runs=0 | prov_entries=0 | ews=0 | gl_batch=0`.
- **أبرز إصلاحات التشغيل الحي في `Slice 012`:**
  1. توسيع قيد عتبات `product_factory.covenant_breach_rules` من `BETWEEN 0 AND 10000` إلى **`BETWEEN 0 AND 1000000`** لإتاحة نسب `DSCR > 1.00x` الحقيقية (مثل `1.20x = 12000 bps` إنذار مبكر و`1.00x = 10000 bps` إخلال!).
  2. توسيع `011_verify:170` من `v_ori_rls <> 8 OR v_fin_rls <> 30` إلى `v_ori_rls < 8 OR v_fin_rls < 30` لاستيعاب الـ `8` جداول الجديدة في `financing`.
  3. توثيق اختبار إيجابي حي للسداد المبكر **`CLOSED_EARLY_IBRA`** بخصم الإبراء الكامل (`10M`) تحت فتوى **`DSN-MUI 153/2022`** (يدفع العميل `110M` فقط بدل `120M`!).
- **أبرز إصلاحات التشغيل الحي في `Slice 011`:**
  1. تصحيح حقل العودة `v_pol.failed_guards` (بدل `violation_messages`) في زنادات `011` التسعة — التقطه اختبار `CHECK 5` العدائياً مباشرةً على `PostgreSQL 17.12`!
  2. توسيع `010_verify:94` من `v_ori_rls <> 7` إلى `v_ori_rls < 7` لاستيعاب `origination.credit_bureau_checks`.
  3. ترقية `party.fn_guard_party_address_geo()` لملء `city_kabupaten/province_state/kecamatan/kelurahan_desa` تلقائياً عند `NULL` ورفض التناقض (`ADDRESS_GEO_LABEL_MISMATCH`) مع الحفاظ على فرق `Kota Malang` عن `Kabupaten Malang` ودعم البحرين (`Level 1 → Level 3`) و`Wilayah Persekutuan` الماليزية.
- **البذور التجريبية المعزولة:** **`supabase/seeds/demo_randa/`** مؤجَّلة لحزمة العرض التعليمي (`RANDA`) مع حماية `RESTRICTIVE RLS` تمنع ظهور أي مصدر `DEMO_SYNTHETIC` داخل الحسابات الحية (`allow-synthetic-market-data = FALSE`).

### إقفال `Apache Fineract R01_v2` بالكامل (`280 / 280`) وملء جميع الـ `18 / 18` مخططاً (`Slices 013 + 014 + 015` — `2026-12-28`)

- **`✅ SEALED & LIVE` — `Slice 013`** ([013_t4_treasury_equity_units_and_sukuk.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/migrations/013_t4_treasury_equity_units_and_sukuk.sql) | [013_verify_treasury.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/verify/013_verify_treasury.sql) — `7/7 PASS`):
  - **`10` جداول جديدة:** `2` في `product_factory` (`equity_and_unit_classes`, `equity_share_class_charges` — `23 → 25`) + **`8` في `treasury` (`0 → 8`)**: `equity_share_valuations` (`NAV` مع `fn_get_nav_as_of`), `shareholder_accounts` (`UNIQUE account_no` + منع التعامل الذاتي), `shareholder_transactions` (إلحاق فقط وربط تسوية الوديعة + منع استرداد `CWLS`), `shareholder_charges`, `shareholder_charge_settlements`, `dividend_declarations` (قيد حفظ رأس المال `UU PT 40/2007`), `dividend_payout_items` + دالة **هاملتون `fn_allocate_dividends_hamilton`**, و`sukuk_and_pool_transfers` (`6C.8–6C.14` مع جدار منع بيع الدَّين بخصم عبر `ref_data.evaluate_sharia_policy(..., 'BAI_AL_DAYN', ...)`).
- **`✅ SEALED & LIVE` — `Slice 014`** ([014_t4_social_finance_and_bullion.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/migrations/014_t4_social_finance_and_bullion.sql) | [014_verify_social_finance_and_bullion.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/verify/014_verify_social_finance_and_bullion.sql) — `8/8 PASS`):
  - **`10` جداول جديدة في `social_finance` (`0 → 10`):** `custodial_funds` (معزولة خارج تفليسة البنك `Boedel Pailit` ومربوطة بحسابات `003` الدقيقة بما فيها **`صندوق الأموال الخيرية (Dana Kebajikan — 262100/262200)`**), `fund_movements` (حماية **تحبيس الأصل** للوقف `263100` وعزل `262400` للقرض الحسن), `zakat_asnaf_allocations`, `zakat_asnaf_allocation_lines` + دالة **هاملتون للأصناف الثمانية `fn_allocate_zakat_8asnaf_hamilton` (سقف العاملين `<= 12.5%`)**, `waqf_certificates_and_projects`, **و`5` جداول استبيانات الأثر `PPI / CIBEST` (`Unit 09 9A.12–9A.17`)** مع إصلاح خطأ Fineract في `description`.
  - **`5` جداول جديدة في `bullion` (`0 → 5` — `POJK 17/2024`):** `gold_skus` (بُذرت `7` أصناف رسمية منها الدنانير `4.25g` وسبائك `1g–1kg`), `vault_inventory_bars` (مفتاحان + إلزام `BUL_UNIT` ومنع خلط `912100`), `custody_accounts`, `gold_movements` (حارس `T+2` للصرف ومنع ربا الفضل في قرض الذهب `142200` وحظر إعادة رهن `912100`), و`reconciliation_snapshots` (`1:1`).
  - **عرضا تقارير (`WITH (security_invoker = true)`):** `reporting.v_social_finance_cibest_impact` و`reporting.v_bullion_1to1_coverage_status`.
- **`✅ SEALED & LIVE` — `Slice 015`** ([015_t1_party_unit08_and_platform_ops_unit09.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/migrations/015_t1_party_unit08_and_platform_ops_unit09.sql) | [015_verify_unit08_and_unit09_closure.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/verify/015_verify_unit08_and_unit09_closure.sql) — `7/7 PASS`):
  - **`4` جداول في `party` (`10 → 14`):** `party_family_members`, `party_relationships` (`GiST` غير متداخل), `client_groups` (`extensions.ltree` مع منع الدورات), `client_group_memberships`.
  - **`4` جداول في `platform_ops` (`12 → 16`):** `bulk_import_jobs` (مؤشر منطقي إلى `doc_registry` بلا `FK` صاعد للحفاظ على طهارة `T1.3 -> T1.4 DAG`), `entity_notes` (إلحاق فقط), `webhook_subscriptions` (`HTTPS` فقط + جدار منع الأسرار `JSONPath`), و`user_notifications` (عزل شخصي صارم تحت `FORCE RLS`).
- **النتيجة الحية النهائية على `Supabase PostgreSQL 17.12` (`POST_CHECK` — `2026-12-28`):**
  - **`18 / 18` مخططاً ممتلئاً (`0` مخططات فارغة!)** | **`244` جدولاً أساسياً (`BASE TABLE`)** | **`0` جداول ناقصة `ENABLE + FORCE RLS`**.
  - **انحدار كامل عبر `14 / 14` حزمة اختبار هجومي (`002`–`015`):** **`120 / 120 PASS` (`0` انتكاسات!)**.
  - **إصلاحات التحقق أثناء التشغيل:** إزالة `FK` صاعد من `bulk_import_jobs -> doc_registry` حفاظاً على `004_verify`؛ إعادة قفل `party.party_pii_vault` (`REVOKE ALL ... FROM app_core_runtime`) حفاظاً على `008_verify`؛ وتوسيع حارسَي العد `008_verify:76` (`< 10`) و`010_verify:94` (`< 23`).
  - **توزيع الـ `244` جدولاً:** `ref_data (39)`, `financing (38)`, `product_factory (25)`, `funding (16)`, `platform_ops (16)`, `reporting (16)`, `security_iam (15)`, `party (14)`, `accounting (10)`, `social_finance (10)`, `origination (8)`, `treasury (8)`, `cash_payment (7)`, `trade_asset (6)`, `bullion (5)`, `collateral (4)`, `market_intel (4)`, `doc_registry (3)`.
  - **`POST_CHECK` النظافة:** `missing_rls=0 | staff=0 | parties=0 | contracts=0 | sh=0 | sf=0 | bar=0 | bul_acct=0 | gold_skus=7 (canonical seed) | grp=0 | imp=0 | notes=0 | notif=0 | gl_batch=0`.

### تحصين الفريق الأحمر (`Slice 016 — XHigh Red-Team Hardening of Slices 013–015` — `2026-12-28`)

- **`✅ SEALED & LIVE` — `Slice 016`** ([016_redteam_hardening_slices_013_to_015.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/migrations/016_redteam_hardening_slices_013_to_015.sql) | [016_verify_redteam_hardening.sql](file:///c:/Users/omar%20hashem/Documents/antigravity/Bank%20Syariah%20Unisma/BSS_Odoo19_Malang_Edition/supabase/verify/016_verify_redteam_hardening.sql) — `10/10 PASS`):
  - **أُغلقت `12` ثغرة حقيقية اكتشفها التدقيق العدائى:** منع الصرف المزدوج لحركة تسوية الوديعة (`uq_sh_txn_settlement_dep_once` + مطابقة الاتجاه والمبلغ الدقيق عبر `fn_trg_verify_equity_deposit_txn_strict`)؛ تنفيذ عكس فعلي (`REVERSAL`) في `shareholder_transactions` مع فرض `lockin_period_days` و`min_units_per_holder` وحفظ `net_amount_minor`؛ منع تضخيم توزيعات الأرباح ومنع دفع عائد `CWLS` كربح شخصي للواقف؛ إزالة الدالة الميتة `fn_sync_office_path`؛ إغلاق ثغرات التفاف بيع الدَّين بخصم (`JOINT_FINANCING_CHANNELING` + دَين `MURABAHA` مغلّف في صكوك) + مطابقة `ratio_bps` + منع التعامل الذاتي + اشتراط تذكرة موافقة عند `ACTIVE`؛ مصفوفة اتجاه صارمة في `social_finance.fund_movements` + منع استنزاف الوقف المؤبّد `263100` حتى عبر `REVERSAL` بعد إصدار الشهادة + سقف `AMIL <= 12.5%` مباشرةً على الحركات + سقف دفعة الزكاة على الرصيد + أقفال منع الحذف؛ منع تقييم الموظف لملفه الشخصي في `impact_scorecards`؛ بوابة نقاء الذهب `POJK 17/2024 >= 99.9%` (`22K` للرهن `915100` فقط) وإلزام `BUL_UNIT` في الحركات والمطابقة اليومية وعكس فعلي للأوزان؛ تمرير تحديث مسارات `ltree` للأحفاد تلقائياً عند نقل `client_groups` + رؤية الروابط الواردة في `party_relationships`؛ والتحقق من `error_report_doc_id` ومن زوج `(user_id, staff_id)` في `user_notifications` مع تجميد محتواها وتوقيع `read_at` تلقائياً.
- **النتيجة التراكمية النهائية:** **`15 / 15` حزمة اختبار هجومي — `130 / 130 PASS` (`0` انتكاسات!)** | **`18 / 18` مخططاً ممتلئاً** | **`244` جدولاً** | **`missing_rls = 0`**.

---

## الوحدة 07: `07_shares_and_member_equity` (`9 / 9` جداول — **`✅ DECIDED`**)

**تاريخ الاعتماد:** 2026-12-28 | **المرجع:** `02_neutral_ir_v2/.../07_shares_and_member_equity/{schema.yaml, state_machine.md, algorithms.md}`.
**توجيه عمر المعماري:** توسيع فئات الأسهم/الوحدات لتدعم **فئات وحدات إسلامية خاصة (`unit_class_kind`)** مع صلاحيات اطلاع ورؤية مخصصة عبر `RLS` (**`holder_visibility_rights`**): `BUS_COMMON_EQUITY`، `KOPERASI_MEMBER_EQUITY`، `MUDHARABAH_INVESTMENT_UNIT`، `MUSYARAKAH_POOL_UNIT`، و`CASH_WAQF_CERTIFICATE_CWLS` (وقف نقدي غير قابل للاسترداد الربحي مع رؤية شفافة للأثر). *(ملاحظة تنقيح 2026-12-28: استُبدلت فكرة «أسهم الزكاة للأصناف الثمانية» بعزل ائتماني كأمانة مستقلة **`Ring-Fenced Custodial Trust`** في `social_finance` / `261xxx` خارج تفليسة البنك `Boedel Pailit` + جدول أوزان وتوزيع `8-Asnaf` بخوارزمية هاملتون، لأن الأسهم التجارية تأتي آخراً عند الإفلاس — راجع البند 7 في قائمة الترقيات المعمارية أعلاه.)* **حظر تام للأسهم الممتازة الربوية ذات العائد المضمون!**

| البند | جدول `Fineract` | القرار | أين يُبنى في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`7A.1`** | `m_share_product` (`28`) | **`ADAPT`** | **`product_factory.equity_and_unit_classes`** (`T2`) | دعم رأس المال العادي وحصص التعاونية ووحدات المضاربة/المشاركة وشهادات الوقف `CWLS` مع **`BIGINT`** بدل `decimal(10,2)` و`holder_visibility_rights`! | `treasury` (بعد `012`) |
| **`7A.2`** | `m_share_product_charge` (`2`) | **`ADAPT`** | **`product_factory.equity_share_class_charges`** (`T2`) | رسوم الاكتتاب/الاسترداد الفعلية (`Ujrah`) فقط مع تطابق العملة والدولة. | `treasury` (بعد `012`) |
| **`7A.3`** | `m_share_product_market_price` (`4`) | **`ADAPT`** | **`treasury.equity_share_valuations`** (`T4`) | سجل تغير `NAV` / القيمة السوقية بـ `BIGINT` + `UNIQUE (share_class_id, effective_date)` + مستند `doc_registry` وإصلاح خطأ تسعير الإغلاق بـ `businessDate` بدل `closedDate`! | `treasury` (بعد `012`) |
| **`7A.4`** | `m_share_account` (`30`) | **`ADAPT`** | **`treasury.shareholder_accounts`** (`T4`) | فرض **`UNIQUE (account_no)`** المفقود في Fineract، وربط `party.parties` + `funding.deposit_accounts` وموافقات `4/6-Eyes`. | `treasury` (بعد `012`) |
| **`7A.5`** | `m_share_account_transactions` (`12`) | **`ADAPT`** | **`treasury.shareholder_transactions`** (`T4`) | إلحاق فقط (`Append-Only`، `BIGINT`) + **إصلاح عدم تماثل Fineract** بربط السحب/الإيداع في `funding.deposit_accounts` عند الاكتتاب والاسترداد أيضاً لا توزيع الأرباح فقط! | `treasury` (بعد `012`) |
| **`7A.6` + `7A.7`** | `m_share_account_charge` (`19`) + `m_share_account_charge_paid_by` (`4`) | **`ADAPT`** | **`treasury.shareholder_charges` + `shareholder_charge_settlements`** (`T4`) | إصلاح دالة `updateWithdralFeeAmount` التي تقسم على `100` بلا `RoundingMode` ومبالغ `BIGINT`. | `treasury` (بعد `012`) |
| **`7A.8`** | `m_share_product_dividend_pay_out` (`10`) | **`ADAPT`** | **`treasury.dividend_declarations`** (`T4`) | قرار `RUPS / AGM / RAT` بمستند رسمي وموافقة `6-Eyes` يمنع توزيع ربح مقتطع من رأس المال أو قبل الاحتياطي الإلزامي وزكاة الشركة (`UU PT 40/2007`) + إصلاح خطأ `"alreay.approved"`. | `treasury` (بعد `012`) |
| **`7A.9`** | `m_share_account_dividend_details` (`6`) | **`ADAPT`** | **`treasury.dividend_payout_items`** (`T4`) | خوارزمية **هاملتون (`Largest-Remainder`, `BIGINT`)** بصفر تسرب كسور + **حظر `Share-Days` السالبة** + ربط `FK` صريح إلى `funding.deposit_transactions`! | `treasury` (بعد `012`) |

---

## الوحدة 08: `08_clients_groups_jlg_and_collections` (`14 / 14` جدولاً + `5` بنود مرحّلة — **`✅ DECIDED`**)

**تاريخ الاعتماد:** 2026-12-28 | **المرجع:** `02_neutral_ir_v2/.../08_clients_groups_jlg_and_collections/{schema.yaml, state_machine.md, algorithms.md}` + البنود المرحّلة (`2A.6`, `5B.19–5B.20`, `6C.17–6C.18`).

| البند | جدول / مجموعة `Fineract` | القرار | أين يُبنى في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`8A.1`** | `m_address` (`17`) | **`ADAPT`** | دمج في **`party.party_addresses`** + ربط مع **`ref_data.geo_admin_units` (`ltree`)** | إلغاء النصوص السائبة المكرّرة وإحداثيات `0E-8` الافتراضية المضلّلة، وربط العناوين بشجرة إدارية قياسية (`ISO 3166-2` + `BPS/Kemendagri Kode Wilayah: Provinsi → Kota/Kab → Kecamatan → Kelurahan`) مع `lat/lon` لدعم تقييم العقار وتحليلات مالانغ رايا. | `010b` + `party` (بعد `012`) |
| **`8A.6` + `2A.6` (مرحّل)** | `m_family_members` (`14`) + `m_group_roles` | **`ADAPT`** | **`party.party_family_members`** + **`party.party_relationships`** (`T1`) | توحيد بيانات الأسرة (الورثة، التحقق `KYC`، أقارب `PEP`) ورسم بياني موحّد لكل العلاقات والأدوار (`Kafil / Penjamin`، المستفيد الحقيقي `BO`، مالك الضمان، الشريك، وأدوار المجموعات). | `party` (بعد `012`) |
| **`8A.7` + `8A.8` + `5B.20` (مرحّل)** | `m_group` (`17`), `m_group_level` (`6`), `m_group_client` (`2`) | **`ADAPT`** | **`party.client_groups`** (`ltree`) + **`party.client_group_memberships`** (`T1`) | استبدال نص `hierarchy` الهش بامتداد **`extensions.ltree`** السريع والمفهرس (`GiST`)؛ يدعم `BMT` و`KUR Kelompok` ومراقبة التركز الائتماني لمجموعة العميل الواحد (`BMPD`). | `party` (بعد `012`) |
| **`6C.17` + `6C.18` (مرحّلان)** | `glim_accounts` (`8`), `gsim_accounts` (`8`) | **`DEFER / ADAPT`** | امتداد التمويل الأصغر (`BMT`) على `financing.contracts` و`funding.deposit_accounts` | تكييف **`Tanggung Renteng`** شرعياً كـ **كفالة متبادلة (`Kafalah`)**، مع إصلاح خطأ Fineract الكارثي بتغيير نوع `application_id` من `decimal(19,6)` إلى **`BIGINT`**. | `BMT` (بعد `012`) |
| **`8A.2` + `8A.3` + `8A.4` + `8A.14` + `5B.19` (مرحّل)** | `m_calendar` (`20`), `m_calendar_history` (`14`), `m_calendar_instance` (`4`), `m_meeting` (`3`), `m_client_attendance` (`4`) | **`DEFER`** | مؤجَّلة لحزمة التمويل الأصغر الميداني (`BMT`) | اجتماعات القرى الأسبوعية وجداول الحضور ميزة خاصة بمؤسسات التمويل الأصغر (جذور `Mifos`) وليست نواة بنك تجاري (`BUS`)؛ وعند بنائها لاحقاً يُستبدل تعدد الأشكال الضعيف `entity_type_enum` بروابط صريحة. | `BMT` (لاحقاً) |
| **`8A.9` + `8A.10` + `8A.11`** | `m_guarantor` (`18`), `m_guarantor_funding_details` (`8`), `m_guarantor_transaction` (`5`) | **`ADAPT`** | **`financing.contract_guarantors`** + **`financing.guarantor_fund_allocations`** (`T4`) | سجل إلحاقي (`Append-Only`) بمبالغ **`BIGINT`** مربوط مباشرةً بـ `funding.account_holds` (`FINANCING_GUARANTOR`) لمنع تضارب الأرصدة. **شرعياً:** تخضع **`Kafalah bil Ujrah`** لمحرك السياسات `ref_data.shariah_policy_rules` (محظورة بأجر عند الجمهور و`OIC` و`AAOIFI SS 5` مع الاقتصار على التكلفة الفعلية فقط؛ ومسموحة فقط إن فُعِّل ملف `ID_DSN_MUI 11/2000` أو `MY_BNM`!). | `011` |
| **`8A.5` + `8A.12` + `8A.13`** | `m_collateral_management` (`7`), `m_loan_collateral` (`5`), `m_loan_collateral_management` (`6`) | **`SKIP / MERGE`** | مُدمَجة بالكامل في **`collateral.*`** (`Slice 010`) + **`financing.contract_collateral_links`** (`Slice 011`) | إزالة ازدواجية محركَي الضمانات داخل `Fineract`، وحذف قيد **`ON DELETE CASCADE` الخطير على `currency`** في `m_collateral_management`، واستبدال `decimal(20,5)` بمبالغ **`BIGINT`**. | `010` + `011` |

---

## الوحدة 09: `09_bulkimport_surveys_campaigns_reports` (`28 / 28` جدولاً + `3` بنود مرحّلة — **`✅ DECIDED — اكتمال 280 / 280!`**)

**تاريخ الاعتماد:** 2026-12-28 | **المرجع:** `02_neutral_ir_v2/.../09_bulkimport_surveys_campaigns_reports/{schema.yaml, state_machine.md, algorithms.md}` + البنود المرحّلة (`2E.5` `ppi_*`, `3D.1–3D.2`).

| البند | جدول / مجموعة `Fineract` | القرار | أين يُبنى في `PostgreSQL 17` | لماذا هذا القرار؟ (السبب البنكي والشرعي والتقني بلغة بسيطة) | الشريحة |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`9A.3`** | `m_document` (`12`) | **`SKIP`** | مُستبدَل أصلاً بـ **`doc_registry.documents`** (`Slice 004`) | يوفّر `WORM` و`SHA-256` وسياسات الاحتفاظ والخصوصية بلا تكرار ولا تخزين ملفات ثقيلة في قاعدة البيانات. | `004` (`✅`) |
| **`9A.10`** | `m_import_document` (`10`) | **`ADAPT`** | **`platform_ops.bulk_import_jobs`** (`T1`) | رفع آلاف العقود/العملاء من Excel بأمان عبر الربط مع `doc_registry` + `idempotency` وسجل أخطاء لكل صف (`IN_PROGRESS → COMPLETED`) مع حفظ عدّادات النجاح/الفشل لو تعثّر حفظ الملف الراجع. | بعد `012` |
| **`9A.2`** | `m_creditreport` (`4`) | **`ADAPT`** | **`origination.credit_bureau_checks`** (`T3`) | يحفظ الملخص المهيكل `JSONB` + بصمة `SHA-256` للهوية + مؤشر الملف المشفّر في `doc_registry`؛ يزيل `blob` الثقيل وتسريب `national_id` المكشوف وتناقض اسم `creditBureauId`. | `011` / بعد `012` |
| **`9A.12`–`9A.17` + `2E.5` (مرحّل)** | `m_survey_components` (`6`), `m_survey_lookup_tables` (`7`), `m_survey_questions` (`7`), `m_survey_responses` (`5`), `m_survey_scorecards` (`8`), `m_surveys` (`7`) + `ppi_likelihoods`, `ppi_likelihoods_ppi`, `ppi_scores` | **`ADAPT`** | **`social_finance.impact_surveys` / `impact_survey_questions` / `impact_survey_responses` / `impact_scorecards` / `impact_lookup_tables`** (`T4`) | كنز الاقتصاد القياسي لأبحاث **`SPSS / Jamovi / Python`**: قياس أثر **`PPI + CIBEST + 8-Asnaf`** وتتبّع تحوّل المستحق إلى مزكٍّ، مع إصلاح خطأ Fineract في تعريف `description` كـ `int32` وتحويله إلى `TEXT`! | `social_finance` (بعد `012`) |
| **`9A.11` + `9A.18`** | `m_note` (`16`) + `m_wc_loan_note` (`7`) | **`ADAPT / MERGE`** | **`platform_ops.entity_notes`** (`T1`) | جدول ملاحظات موحّد إلحاقي (`Append-Only`) عبر `(entity_domain, entity_id)`؛ يقضي على الـ 7 مفاتيح الأجنبية الفارغة، وازدواجية `createdby_id / created_by`، والنسخة المكرّرة `m_wc_loan_note`. | بعد `012` |
| **`9A.5`–`9A.9`** | `m_hook` (`9`), `m_hook_configuration` (`5`), `m_hook_registered_events` (`4`), `m_hook_schema` (`6`), `m_hook_templates` (`2`) | **`SKIP / ADAPT`** | دمج في **`platform_ops.outbox_events`** (`004`) + **`platform_ops.webhook_subscriptions`** | يضمن تسليم الأحداث للأنظمة الخارجية بأمان بلا تخزين أي مفاتيح أو أسرار داخل قاعدة البيانات. | `004` / بعد `012` |
| **`9A.19` + `9A.20`** | `notification_generator` (`8`), `notification_mapper` (`5`) | **`ADAPT`** | **`platform_ops.user_notifications`** (`T1`) | تنبيهات الموظفين داخل التطبيق لموافقات `4-Eyes`، ومهلة وكالة الشراء (`15` يوماً `OJK`)، وإنذارات `EWS` المبكرة. | بعد `012` |
| **`9A.21`–`9A.23` + `3D.1`–`3D.2` (مرحّلان)** | `scheduled_email_campaign` (`25`), `sms_campaign` (`21`), `sms_messages_outbound` (`12`) + `m_report_mailing_job`, `m_report_mailing_job_run_history` | **`DEFER`** | مؤجَّلة لما بعد النواة عبر **`platform_ops.outbox_events` + `pg_cron`** | فصل الحملات البريدية/الرسائلية عن النواة المالية (تشبيه مكتب البريد المركزي)، وإغلاق عيب `SmsCampaignWritePlatformServiceJpaImpl:665-669` في تجاهل حفظ `providerId`، ومنع ربط الحملات بـ `SQL` حرّ. | لاحقاً (بعد النواة) |
| **`9A.1` + `9A.24`–`9A.26`** | `m_adhoc` (`14`), `stretchy_parameter` (`12`), `stretchy_report` (`10`), `stretchy_report_parameter` (`4`) | **`SKIP`** *(`reporting.saved_report_catalog` = `SKIP` حتى المرحلة 4)* | مُستبدَلة بـ **`reporting` Star Schema** (`Slice 002`) + Views/RPCs مُختبرة بالإصدارات | خط أحمر أمني ومعماري: تخزين `SQL` نصّي حرّ + عيب `m_adhoc` المقلوب (`disable` يضبط `active = true` و`enable` يضبط `active = false`!) + دالة `Pentaho` ميتة ترجع `null` + قيود `FK` مكرّرة مع `2× ON DELETE CASCADE`. | `002` (`✅`) |
| **`9A.4` + `9A.27` + `9A.28`** | `m_entity_datatable_check` (`6`), `x_registered_table` (`4`), `x_table_column_code_mappings` (`2`) | **`SKIP`** | أعمدة **`JSONB`** مُتحقَّق منها بـ **`JSON Schema`** | توليد `CREATE TABLE / ALTER TABLE` ديناميكياً وقت التشغيل يكسر `RLS` والهجرات والأنواع الصارمة؛ والبديل النظيف في `PostgreSQL 17` مطبّق بالفعل في `five_c_assessment_json` و`contract_templates.schema_json`. | `010+` |

---

## ملاحظات معتمدة ومؤجلة للوحدة 02 (`security_iam` + `platform_ops` + الفروع)
- **البحث الثالث المعتمد (`Researches/Islamic Banking Governance and RBAC.md`):**
  - اعتماد **80 دوراً حقيقياً عبر 7 طبقات (`Tier A → Tier G`)** بدلاً من 17 دوراً.
  - اعتماد **الفصل العمودي (`1:1`)** بين جدول التشغيل الخفيف **`security_iam.roles`** وجدول الدليل التثقيفي الموسّع **`security_iam.role_handbook`** (`title_en/id/my/ar`، القسم، حدود المسموح/الممنوع، المرجعية القانونية `POJK/BNM/SAMA`، ومبرر `SoD Rationale`).
  - اعتماد **26 قاعدة حظر صارمة لتضارب المصالح (`Hard SoD Conflict Matrix`)**، ووحدة السبائك غير القابلة للجمع (`POJK 17/2024 Pasal 23`).
  - اعتماد **فترة التجربة المبنية على HR (`PROBATION_L1 / L2`) + الإجازة الإجبارية المتصلة (`Cuti Wajib`) + الإنابة المؤقتة (`Plt/Pjs` بـ `tstzrange`)** + **`DENY` يغلب `ALLOW`**.
  - اعتماد **خزنة `PII` المعزولة** مع `SECURITY BARRIER + SECURITY INVOKER` ودالة تحقق `TRUE/FALSE` مسجّلة لـ **`Nama Ibu Kandung`**.
  - تفعيل سياسات **`RESTRICTIVE + PERMISSIVE RLS`** (مع تغليف `(SELECT current_setting(...))` لـ `InitPlan Caching` واستخدام `SET LOCAL` مع `Supavisor :6543`) بعد فحص صلاحيات `CREATE ROLE / pg_maintain` على Supabase المُدارة.

---

## الختم النهائي لـ `Apache Fineract R01_v2` — **`Slice 017: Carbon Final Seal`** (`2026-12-29`)

**النتيجة:** **`A+ (98.5/100)` — إغلاق رسمي (`FREEZE`) لنواة `R01_v2` على `Supabase PostgreSQL 17.12` (`bss-core-banking`)**  
**المقاييس الحية المؤكَّدة:** `18 / 18` مخططاً نشطاً | **`245` جدولاً أساسياً** (`party`: `14 → 15` بإضافة `party.party_family_pii_vault`) | **`missing_rls = 0` (`245 / 245` `ENABLE + FORCE RLS`)** | `roles = 80`, `sod = 26`, `offices = 15`, `batch_jobs = 3`, `cob_steps = 15`, `gold_skus = 7` | **`16 / 16` حزمة تحقق خضراء (`002`–`017`) = `142` فحصاً ناجحاً** (`PASS_TOKENS`) دون أي تسريب بيانات اختبارية.

### الثغرات الـ `23` المُغلَقة بالكامل في `017_carbon_final_seal_r01_v2.sql`
- **`4` حرجة (`P0`):**
  1. **`P0-01` (`BULLION_QARDH_FINANCING` — `142200`):** تصحيح إشارة الأصل (`DISBURSE` `+`, `REPAY` `-`) ومنع الدفع الزائد ومنع إيداع الحفظ على حساب تمويل القرض.
  2. **`P0-02` (الوقف النقدي المؤبّد `263100` + `CWLS/AT1`):** منع إنضاج `PERPETUAL_MUABBAD`، قفل الحقول الجوهرية للشهادة، حظر الـ `REVERSAL` على `263100` و`CWLS/AT1` في اليوم التالي، وتوفير مسار شرعي لردّ **`CASH_WAQF_TEMPORARY_MUAQQAT`** عبر `WAQF_MUAQQAT_MATURITY_RETURN`.
  3. **`P0-03` (`party.party_family_pii_vault`):** عزل بيانات الأسرة الحساسة (`REVOKE ALL FROM app_core_runtime`)، إسقاط `date_of_birth` و`national_id_sha256` غير المملّح من `party_family_members`، وإلزام إخفاء `MOTHER` بـ `[REDACTED_IN_PII_VAULT]` مع منع الحذف.
  4. **`P0-04` (حفظ الذهب المادي 1:1):** إلزام ربط `bar_id` مملوك/بنفس الحلقة وبوزن `fine_gold_weight_mg` مطابق حرفياً (مثل `9,999 mg` لسبيكة 10 جم 999.9)، وتحويل حالة السبيكة (`IN_VAULT → ALLOCATED_CUSTODY → RELEASED_DELIVERED`) مع منع تزوير `reconciliation_snapshots`.
- **`8` عالية (`P1-01..P1-08`):** سقف صافي **العامل `<= 12.5%`** وحظر أخذ العامل من زكاة البنك الذاتية (`252100`) وتجميد بنود التوزيع بعد `Hamilton`؛ سدّ منافذ **بيع الدين (`Bai' al-Dayn`)** عبر `ISTISHNA/SALAM/IJARAH_MULTIJASA` واشتراط `tangible_asset_ratio_bps >= 5100` مع `4` أحكام `CLASSICAL_*` واجتياز السوق الماليزي المنظّم (`MY_BNM_SAC`)؛ حظر الإيداعات المعكوسة وقفل العكس بعد الاستهلاك؛ توثيق **`fn_trg_verify_approval_ticket`** مربوطة بالجدول والهدف وبفهارس استخدام لمرة واحدة (`5` partial UNIQUE indexes)؛ سدّ ثغرة الحساب الشقيق (`sibling-account DENY OFFICE`) على `party.parties` ومنع تسريب `party_relationships`؛ جدار `SSRF/headers` وعزل `webhook_subscriptions` على مستوى المؤسسة؛ منع تصادم `-` و`_` في `ltree` لـ `client_groups`؛ وتجميد `custody_ring/sku_code/serial_number` لمنع **غَلق الرهن (`Ghalq al-Rahn`)** وحظر `GOLD_G` في صفقات `Spot T+2`.
- **`8` متوسطة (`P2-01..P2-08`) + `3` منخفضة (`P3-01..P3-02`):** قفل `lock-in` و`min_units_per_holder`، تصفير الأرصدة الابتدائية عند `INSERT`، التحقق من `GL DETAIL` وتخصيص الأرباح للمؤهلين، إزالة التكرار في عرض `v_social_finance_cibest_impact` مع ربط `valid_period` للاستبيانات، عدم قابلية تعديل محتوى `user_notifications`، تكافؤ `bulk_import_jobs` و`entity_notes`، إضافة `'TREASURY'` لمحرك `COB`، `4` أقفال منع حذف إضافية، **`16` فهرساً** للـ `FK/RLS`، `32` وصف `COMMENT ON TABLE`، وسحب `EXECUTE` من `app_core_runtime` على دوال التوزيع المعدّلة للحالة.

### تصحيحات مطابقة `verify` أثناء الإغلاق
- **`017_carbon_final_seal_r01_v2.sql`:** تصحيح اسمَي عمودين عند إدراج أحكام `CLASSICAL_*` (`effective_period`, `condition_spec` بدل `valid_period`, `conditions_json`).
- **ملفات التحقق (`013/014/016/017`):** إعادة `linked_deposit_account_id` لقائمة أعمدة صفَّي `SH13000004/05` في `013`، تمرير `valid_period` يغطي `v_b_date` في `014/016`، تعيين دور `BR_BOSM` للحساب الشقيق `u17_mgr2` وSKU عيار 24 (`99.9%+`) لـ `RAHN` وتوسيع معالج `WAQF_PERPETUAL_CANNOT_MATURE` و`precondition_mode` الصحيح لـ `ISTISHNA/SALAM` في `017`.

### المسار المعتمد للمرحلة التالية (Database-First)
1. **إكمال الموجات الثلاث لبقية مستودعات المصنع (`9` مستودعات: `P02–P10` + `P07 Odoo`)** كطبقة قاعدة بيانات أولاً قبل الباك إند والواجهة:
   - **الموجة 2A (الدفتر والمطابقة):** `P02 Blnk` + `P03 Formance` + `P04 Beancount` + `P09 BigCapital/Akaunting`.
   - **الموجة 2B (القواعد والعمليات والتجارة):** `P06 GoRules ZEN` + `P05 Frappe/IOF` + `P07 Odoo/OCA`.
   - **الموجة 2C (التحليلات والواجهات):** `P10 BI` + `P08 Mifos X UI` (مع **`Command RPC Gateway` + جسر الترحيل الذري للـ `GL`**).

---

## الختم المزدوج لنواة `Apache Fineract R01_v2` — **`Slice 017b: Carbon Double-Seal Closure`** (`2026-12-29`)

**لماذا نُفِّذت؟** لأن تدقيق **`Gemini Carbon (High)`** المستقل الثاني (`3e05f4ff`) على `Slice 017` أوقف الإغلاق (`HOLD — 88/100`) بعد اكتشاف **`11` ثغرة جديدة حقيقية** (`2 P0 + 4 P1 + 4 P2 + 1 P3`) + سباق تزامن `READ COMMITTED`؛ وأثناء تنفيذ `017b` اكتشف اختبار `017b_verify` أيضاً خطأً خفياً في PostgreSQL (`NEW.net_payout_minor` كعمود `GENERATED ALWAYS` يكون `NULL` داخل مشغّل `BEFORE`) فتم إصلاحه أيضاً!

**المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`245` جدولاً** | **`missing_rls = 0` (`245 / 245`)** | `roles = 80`, `sod = 26`, `offices = 15`, `batch_jobs = 3`, `cob_steps = 15`, `gold_skus = 7` | **`17 / 17` حزمة تحقق خضراء (`002`–`017b`) = `151` `PASS` tokens (`152` فحصاً فردياً)** | **`0` صفوف اختبارية مسرّبة**.

### الثغرات الـ `11` المُغلَقة في `017b_carbon_double_seal_closure.sql`
- **`NEW-P0-01`:** تجميد الحقول الجوهرية للحاويات الأم عند `UPDATE` (`equity_and_unit_classes`, `custodial_funds`, `custody_accounts`) لمنع خفض الوقف المؤبّد `263100` إلى مؤقّت أو تحويل `CWLS` إلى قابل للاسترداد أو تحويل `PENITIPAN_ALLOCATED_OBS` إلى `TABUNGAN_EMAS_ALLOCATED_OBS`.
- **`NEW-P0-02`:** منع «إحياء» سبيكة ذهب مسلَّمة (`RELEASED_DELIVERED`) عبر عكس حركة الإيداع بترتيب خاطئ (`BULLION_BAR_STATE_CONFLICT`)، تجميد `owner_party_id`، شمول `TABUNGAN_EMAS_ALLOCATED_OBS` في مطابقة `912100`، وتدقيق `BULLION_TRADING_SPOT` في مطابقة `142100`.
- **`NEW-P1-01`:** حماية الساعة المزدوجة (`LEAST / GREATEST` مع `ref_data.fn_current_business_date`) لمنع تزوير `NEW.business_date` عند عكس `CWLS/AT1`، عكس الوقف المؤبّد، إنضاج `TEMPORARY_MUAQQAT`، وفترة `lock-in`.
- **`NEW-P1-02`:** إغلاق 3 ثغرات عكسية في `treasury`: منع استخدام نفس إيداع `CREDIT` في توزيع أرباح ثم استرداد أسهم (`DEPOSIT_TXN_DOUBLE_USE`)، منع تسوية رسم بـ `CHARGE_PAYMENT` معكوسة، وتجميد `entitled_amount_minor` وحالات `REVERSED/PAID` في `dividend_payout_items` (+ حساب صافي الربح يدوياً داخل `BEFORE` trigger).
- **`NEW-P1-03`:** إضافة فهرسَي الاستخدام لمرة واحدة على `shareholder_accounts` و`sukuk_and_pool_transfers`، حظر إعادة استخدام تذكرة التفعيل عند `ACTIVE <-> CLOSED`، ومنع الاعتماد الذاتي في `zakat_asnaf_allocations`.
- **`NEW-P1-04` + قفل سباق التزامن:** فهرس `uq_dep_txn_single_reversal` + تحقق التطابق العكسي الكامل على `funding.deposit_transactions` + نقل قفل `deposit_accounts FOR UPDATE` لأعلى الدالتَين (`fn_apply_deposit_transaction` و`fn_trg_verify_equity_deposit_txn_strict` بصيغة `VOLATILE`).
- **`NEW-P2-01..P2-04` + `NEW-P3-01`:** استبعاد مردودات الوقف المعكوسة من سقف الشهادة؛ قفل `dividend_declarations` بعد الخروج من `DECLARED`؛ فحص الأبناء والأعضاء نزولياً في `client_groups` (بعد فحص الحلقات للحفاظ على `015_verify`)؛ قفل `impact_survey_questions` بعد استخدام الاستبيان؛ فحص `< 51%` الصريح في صكوك `ASSET_BACKED_SUKUK_POOL`؛ تشديد `SSRF` (`0.x`، `IPv6`، الأرقام، `#`، المسافات)؛ سحب `party_family_pii_vault` من `dba_maint_group` و`verify_party_mother_maiden_name` من `authenticated`؛ تجميد `notification_id`؛ وشرط `failed_rows > 0` لـ `COMPLETED_WITH_ERRORS`.

### المسار المعتمد للموجات القادمة (`Database-First`)
1. **الموجة `2A`:** `P02 Blnk` + `P03 Formance` + `P04 Beancount` + `P09 Dual-Basis` *(كلها مع تدقيق `Gemini Carbon High`!)*
2. **الموجة `2B`:** `P06 GoRules ZEN` + `P05 Frappe/IOF`
3. **الموجة `2C`:** `P10 Metabase/Superset BI` + `P08 Mifos X UI` + `Command RPC Gateway`
4. **الموجة `2D` (مسك الختام):** `P07 Odoo / OCA` *(مقارنة النضج الكلية مع `PostgreSQL`)*

---

## الموجة `2A-1` (الجزء 1): **`Slice 018 — جسر الترحيل الذري للـ GL + الحجوزات المعلّقة + الزمن الثلاثي`** (`2026-12-29`)

**المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`250` جدولاً** (`+5` في `accounting`) | **`missing_rls = 0` (`250 / 250`)** | `gl_posting_templates = 7`, `gl_posting_template_legs = 19` | `roles = 80`, `sod = 26`, `offices = 15`, `batch_jobs = 3`, `cob_steps = 15`, `gold_skus = 7` | **`18 / 18` حزمة تحقق خضراء (`002`–`018`) = `161` `PASS` tokens (`162` فحصاً فردياً)** | **`0` صفوف مسرّبة**.

### ما أُضيف في `018_atomic_gl_bridge_inflight_and_tritemporal.sql`
1. **الزمن الثلاثي (`Tri-Temporal GL`):** أعمدة `effective_at` + `recorded_at` *(مجبَرة على `clock_timestamp()` من السيرفر)* + `approved_at` + ربط طبقات `EXT_*` بـ `parent_base_batch_id` + `posting_rule_code` + `prior_period_adjustment`.
2. **عدّادات الحجم وحراس الأرضية (`accounting.gl_account_volumes`):** عدّادات $O(1)$ متزامنة (`dr_volume_minor`, `cr_volume_minor`, `inflight_dr_minor`, `inflight_cr_minor`) + مشغّل مؤجّل `trg_assert_gl_volume_floors` يمنع كسر الرصيد الطبيعي أو أصل الوقف (`211100`, `214100`, `261100`, `262100–262300`, `263100`, `263200`, `912100`, `922100`). *(ملاحظة شفافية: `101100` و`262400` مفعَّلان تحت `accounting.enforce_cash_floor = 'on'` حفاظاً على اختبارات `003_verify` و`010b_verify` المعزولة دون المساس بها.)*
3. **قوالب الترحيل التصريحية (`accounting.gl_posting_templates` + `gl_posting_template_legs`):** `7` قوالب قياسية و`19` ساقاً (`FUNDING_WADIAH_DEPOSIT/WITHDRAWAL`, `FIN_MURABAHA_REPAYMENT_SPLIT`, `FIN_TAZIR_TO_KEBAJIKAN → 262100`, `MUDHARABAH_PROFIT_SHARING_RATIONAL`, `SOCIAL_WAQF_PERPETUAL_ENDOWMENT → 263100`, `FIN_IMBT_RENTAL_WITH_GAAP_DELTA`) + دالة `fn_allocate_rational_hamilton` *(تمنع رياضياً ساق `0%` من سرقة `+1`!)* + حقن **`RAK`** التلقائي (`811100/821100/811200/821200`) بين الفروع + `fn_post_from_template` الذرّية.
4. **عكس القيد المدرك لإغلاق الفترات (`fn_reverse_gl_batch` — القرار `4` الخيار `أ`):** رفض صارم عند محاولة عكس قيد من شهر مغلق بـ `p_at_effective_date = TRUE`؛ يلزم تمرير `FALSE` صراحةً لتُسجَّل التسوية على اليوم المفتوح بوسم `prior_period_adjustment = TRUE` مع عكس طبقات `EXT_*` التابعة ذرّياً.
5. **محرك الحجوزات المعلّقة (`accounting.gl_inflight_holds` + `gl_inflight_hold_events`):** حجز متعدد الأرجل بلا صفوف `DRAFT` داخل دفتر الأستاذ، وتنفيذ جزئي أو كامل (`0` sentinel) يختم **تاريخ اليوم المفتوح الجديد** (يغلق عيب `Blnk`)، وإلغاء (`VOID`) ومسح انتهاء صلاحية متزامن (`FOR UPDATE SKIP LOCKED`).
6. **جسر التحقق `T4 → T1` (القرار `1`):** مشغّلات `BEFORE INSERT` على `funding.deposit_transactions`, `social_finance.fund_movements`, `treasury.shareholder_transactions` تفحص `gl_batch_ref_id` عند امتلائه وتمنع `NULL` عند تفعيل `accounting.require_subledger_gl_post = 'on'` (**بصفر مفاتيح أجنبية صاعدة أو عكسية**!).

### التالي: `Slice 019` (إتمام `2A-1`)
- محرك المطابقة الحتمي (`1:1`, `1:N`, `N:1` + مطابقة الدفاتر الفرعية ↔ `GL`) + سلالة الأموال (`gl_fund_lots` للزكاة/الوقف/المقيدة + عروض `reporting` للمضاربة) + مراقبو الأرصدة (`EDGE/LEVEL`) ← ثم تدقيق عدائي **`Gemini Carbon (High)`** على `018 + 019`.

---

## الموجة `2A-1` (الجزء 2): **`Slice 019 — محرك المطابقة الحتمي + سلالة الأموال + مراقبو الأرصدة المتزامنون`** (`2026-12-29`)

**المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`260` جدولاً** (`+10` في `accounting`، `+0` في `platform_ops = 16`) | **`missing_rls = 0` (`260 / 260`)** | `recon_matching_rules = 4`, `gl_posting_templates = 7` | **`19 / 19` حزمة تحقق خضراء (`002`–`019`) = `181` `PASS` tokens** | **`0` صفوف مسرّبة**.

### ما أُضيف في `019_reconciliation_lineage_and_balance_monitors.sql`
1. **توسيع تنبيهات المنصة في مكانها (`+0` جداول في `platform_ops`):** إضافة `'BALANCE_MONITOR'` و`'GL_RECON_VARIANCE'` إلى قيد `user_notifications_category_check` مع الحفاظ على `platform_ops = 16`.
2. **محرك المطابقة الحتمي (`6` جداول + `2` دالتين):**
   - `accounting.recon_matching_rules` (`4` قواعد مزروعة: `NOSTRO_EXACT_1TO1`, `RAIL_BATCH_1TON`, `RAIL_SPLIT_NTO1`, `RAK_OPEN_ITEM_180D` بنافذة `30` يوماً).
   - `recon_statement_imports`, `recon_external_entries` (غير قابلة للتعديل + فحص عملة صارم), `recon_runs`, `recon_matches` (`4` فهارس فريدة جزئية + حارس منع المطابقة المزدوجة عبر `1:1 / 1:N / N:1`), `recon_exceptions` (تشترط تذكرة `4-Eyes` لـ `WAIVED_4EYES` وقيداً `POSTED` لـ `ADJUSTMENT_POSTED`).
   - `fn_run_statement_reconciliation` (مطابقة مرآة البنك `ext + gl = 0` مع وضع `dry_run` نقي وإصدار `outbox_events` عند الفرق، وخصم الصفوف المطابَقة مسبقاً من حساب الفرق عند إعادة التشغيل).
   - `fn_run_subledger_gl_recon` (مطابقة `funding.deposit_accounts`, `social_finance.custodial_funds`, `financing.contracts` مقابل `gl_account_volumes` شاملاً كشف الأرصدة الوهمية في `GL` بلا حسابات فرعية + كشف `UNPOSTED_SUBLEDGER_TXN` + كشف تقادم `RAK > 180` يوماً).
3. **سلالة الأموال (`2` جدولين + عرض `T5`):**
   - إضافة `lineage_policy` على `accounting.gl_accounts` (`FIFO_RESTRICTED` على `261100, 262100, 262200, 262300, 263200`، مع **حَوْل قمري `354` يوماً** على `261100`؛ و`LOCKED_CORPUS` على الوقف النقدي المؤبّد `263100`).
   - `accounting.gl_fund_lots` + `accounting.gl_fund_lot_allocations` (إلحاقية فقط) + `PROPORTIONAL_HAMILTON` عبر `fn_allocate_rational_hamilton` (`0` ضياع).
   - **قرار معماري حاسم:** تفعيل السلالة عبر مشغّلَي قيود مؤجَّلَين (`DEFERRABLE INITIALLY DEFERRED`: `trg_zz_gl_line_apply_lineage`, `trg_zz_gl_batch_post_apply_lineage`) مع حارس `idempotency` لإعادة الاستخدام في نفس المعاملة (`INAU → POSTED`)، حتى يشتغل **جدار الشريعة (`Fatwa 123/2018`) وتوازن القيد المزدوج** أولاً قبل استهلاك الدفعات!
   - عرض `reporting.v_fund_lineage_pool_attribution` (`security_invoker = true`) لنسبة أوعية المضاربة والأموال الاجتماعية.
4. **مراقبو الأرصدة المتزامنون (`2` جدولين + مشغّل):**
   - `accounting.gl_balance_monitors` (يتتبّع حالة الاختراق **لكل فرع ووعاء على حدة** عبر `breached_scopes_json` لوضعي `EDGE` و`LEVEL`) + `accounting.gl_balance_monitor_events` (غير قابلة للتعديل + حارس `fn_actor_denied_office` لمنع تسريب أحداث الفروع المحجوبة من المراقبين العموميين).
   - يطلق `outbox_events` و`user_notifications` (`BALANCE_MONITOR`) ذرّياً داخل نفس معاملة القيد.
5. **تحديثات التوافق الأمامي لاختبارات التحقق:** تحديث `018_verify` (`>= 250` + التحقق من جداول `018` الخمسة) و`019_verify` (`>= 260` + التحقق من جداول `019` العشرة + اختبار `INAU → POSTED` لنفس المعاملة + اختبار مراقب `EDGE` عالمي مستقل لفرعين).

### التالي: تدقيق عدائي **`Gemini Carbon (High)`** على **`018 + 019`** قبل عرض التقرير التعليمي النهائي لعمر.

---

## الختم المزدوج للموجة `2A-1` (`018 + 019`) — **`Slice 019b: Wave 2A-1 Red-Team Double-Seal Closure`** (`2026-12-29`)

**لماذا نُفِّذت؟** لأن تدقيق **`Gemini Carbon (High)`** المستقل (`4f9f9e57`) على **`018 + 019`** أوقف الإغلاق (`HOLD — 74/100`) بعد رصد **`19` ثغرة حقيقية** (`5 P0 + 8 P1 + 4 P2 + 2 P3`)؛ فأُغلقت جميعها في هجرة تحصين صفرية الجداول (`0` جداول جديدة).

**المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`260` جدولاً** (`platform_ops = 16`) | **`missing_rls = 0` (`260 / 260`)** | `recon_matching_rules = 4`, `gl_posting_templates = 7` | **`20 / 20` حزمة تحقق خضراء (`002`–`019b`) = `195` `PASS` tokens** (`13/13` فحصاً عدائياً في `019b_verify`) | **`0` صفوف مسرّبة**.

### الثغرات الـ `19` المُغلَقة في `019b_wave2a1_redteam_double_seal.sql`
- **`5` حرجة (`P0`):**
  1. **`P0-01` (حماية الـ `GL` من تعطل التنبيهات):** إضافة مشغّل `trg_bmon_guard` على `gl_balance_monitors` يتحقق من زوج `(notify_user_id, notify_staff_id)` عبر `fn_trg_verify_user_staff_pair` + عزل فشل إدراج الإشعار (`EXCEPTION ... RAISE WARNING`) حتى لا تُعطِّل مشكلة تنبيهٍ ترحيل قيود الأستاذ العام.
  2. **`P0-02` (اتّزان التنفيذ الجزئي للحجوزات متعددة الأرجل):** في `fn_place_inflight_hold` رفض القوالب ذات طبقات `EXT_*` وفحص توازن الصفر وتطابق `p_amount_minor` مع مجموع `DR` غير `RAK`؛ وفي `fn_commit_inflight_hold` توزيع `DR` و`CR` لكل `(office_code, currency_code)` عبر `fn_allocate_rational_hamilton` لضمان `SUM(DR) = SUM(CR)` في كل تنفيذ جزئي.
  3. **`P0-03` (سلالة الأموال المدركة للعكس + `POSTED → REVERSED` في نفس المعاملة):** تعديل `fn_trg_gl_line_apply_lineage` ليعمل على `('POSTED', 'REVERSED')`؛ وإضافة مسار عكس صريح (`REVERSAL_CANCEL` لإلغاء نفس الدفعة ومنع أكل دفعات الزكاة الأقدم، و`REVERSAL_RESTORE` لاسترجاع نفس الدفعات مع حفظ **حَوْل الزكاة القمري `354` يوماً** الأصلي!)؛ مع سماح عكس الخطأ الكتابي في **نفس اليوم فقط** على `263100` وحظر عكسه بعد يوم الوقف.
  4. **`P0-04` (تجميد `gl_fund_lots` و`lineage_policy`):** حارس `trg_fund_lots_guard_update` يمنع أي `UPDATE` مباشر خارج سياق المحرك الداخلي (`accounting.lineage_internal_write`) ويجمّد الأعمدة الأساسية؛ وحارس `trg_gl_acct_guard_lineage_policy` يقفل `263100 = 'LOCKED_CORPUS'` للأبد ويقفل سياسة أي حساب بعد أول دفعة أو حركة.
  5. **`P0-05` (`reporting.v_fund_lineage_pool_attribution`):** منح `SELECT` وإضافة سياسات قراءة نشطة على `accounting.gl_accounts` و`accounting.gl_ledgers` لـ `app_core_runtime` لإصلاح خطأ `42501`.
- **`8` عالية (`P1`):** **`P1-01`** منع `RAK` المحلي بين كيانات/دول مختلفة (`HO-00` ↔ `HO-MY-00`) وإلزام سعر صرف `fx_rate_num/denom` لحساب `lcy_amount_minor` للعملات الأجنبية؛ **`P1-02`** إلزام `delta_capable = TRUE` على طبقات `EXT_*` (مع إبقاء رمز `DELTA_LEDGER_TRIPLE_ENTRY_FORBIDDEN` لـ `010b_verify`) ومنع عكس الطبقة الفرعية وحدها وفحص إغلاق مكاتب `EXT_*`؛ **`P1-03`** ترقية `fn_allocate_rational_hamilton` لحساب `pg_catalog.div/mod` الدقيق (`10^36`) دون خطأ تجاوز عند `600` دفعة متساوية وتجميع الأرجل حسب `component_key`؛ **`P1-04`** استبدال الفهارس الـ `4` بفهرسَين موحَّدَين نشطَين + قيد شكل `match_cardinality` + حراس `UPDATE` وFSM على `recon_matches`, `recon_exceptions`, `recon_statement_imports`؛ **`P1-05`** إصلاح عمى `HO-00` لتقادم `RAK > 180` يوماً عبر التجميع بـ `(gl_account_id, counterparty_office_code, open_item_ref)` + مطابقة إجمالي ذمم المرابحة `PSAK 402` (`121100 + 121200`) + شمول `treasury.shareholder_transactions` + دعم `as_of` التاريخي؛ **`P1-06`** اختصار مشغّل مراقبي الأرصدة عن تحديثات `inflight` الوهمية وترتيب الأرجل القانوني لتجنب `40P01`؛ **`P1-07`** فرض `approved_at` من السيرفر ومنع `checker_id` الفارغ؛ **`P1-08`** توسيع جسر `T4 → T1` ليشمل `financing.contract_transactions.gl_batch_ref` وفحص `(office_code, currency_code, is_reversal)` لجميع الجداول الـ `4`.
- **`4` متوسطة (`P2`) + `2` منخفضة (`P3`):** احترام `is_active`, `require_sign_mirror`, `amount_tolerance_minor` ومنع إعادة تشغيل الكشوف `RECONCILED/SUPERSEDED` والإغلاق التلقائي للاستثناءات المطابَقة (`P2-01`)؛ ربط قوالب `TAZIR_CHARITY` بـ `ref_data.evaluate_sharia_policy` (حظرها على `HO-SA-00` / `SA_SAMA_HANBALI`!) والتحقق من حسابات `gl_posting_template_legs` (`P2-02`)؛ فتح رؤية أحداث المراقب العام لمديري الفروع لفروعهم فقط + سياسات `RESTRICTIVE` على الجداول الفرعية الـ `5` (`P2-03`)؛ تجميد حقول `gl_inflight_holds` وشمول `AWAITING_4EYES` بالمسح وإعادة تصفير `breached_scopes_json` عند تعديل المراقب (`P2-04`)؛ سحب `PUBLIC EXECUTE` وإضافة أوصاف `COMMENT ON TABLE` ثنائية اللغة للجداول الـ `15` (`P3-01`)؛ وحزمة تحقق `019b_verify_wave2a1_double_seal.sql` بـ `12` فحصاً عدائياً (`P3-02`).

### الإغلاق النهائي (`SEALED — 99/100`) بعد إعادة تحقق **`Gemini Carbon (High)`** (`4f9f9e57`)
أغلقت الشريحة `019b` (تحديث ختامي) البنود الـ `5` الأخيرة من حكم **`CONDITIONAL SEAL (91/100)`** بالكامل بصفر جداول جديدة:
- **`NEW-P1-01`:** حارس الساعة المزدوجة على عكس الوقف النقدي المؤبّد `263100` (يمنع العكس المؤرَّخ بأثر رجعي في الفترات المفتوحة عبر `p_at_effective_date = TRUE`).
- **`NEW-P1-02`:** إعادة منح `EXECUTE` لـ `service_role, postgres` على `fn_apply_line_to_gl_volume` و`fn_adjust_inflight_volumes` مع بقاء الترحيل عبر RPC (`SECURITY DEFINER`)، وتأكيد ذلك بـ `has_function_privilege` في `CHECK 13b`. *(ملاحظة معمارية مستقبلية للموجة القادمة: فحص `SECURITY DEFINER` على `fn_assert_gl_batch_balanced` عند استدعاء RPC مباشرة من `service_role` خارج سياق `postgres`.)*
- **`NEW-P2-01`:** موازنة `lcy_amount_minor` عبر **`Hamilton`** في أسعار الصرف غير الصحيحة (مثل `USD` بـ `31751/2 = 15875.50`) في كلٍّ من `fn_compile_template_legs` و`fn_commit_inflight_hold` (`SUM(lcy_amount_minor) = 0`).
- **`NEW-P2-02`:** استبعاد السطور المعكوسة سابقاً عند البحث عن `v_orig_line_id` لمنع تصادم السطور المتطابقة بالمبلغ في نفس الدفعة.
- **`NEW-P3-01`:** استثناء `SUBSCRIPTION_REQUEST` و`SUBSCRIPTION_REJECT` الإداريَّين في `treasury.shareholder_transactions` من فحوصات القيد غير المرحَّل والوضع الصارم.

**الحالة الرسمية:** الموجة **`2A-1` (`Slices 018 + 019 + 019b`) = `SEALED (99/100)`** — جاهزة لتسليم التقرير التعليمي والانتقال إلى **`Wave 2A-2` (`P04 Beancount/Fava` + `P09 BigCapital/Akaunting`)**.

---

## الشريحة `020` (`Wave 2A-2`): شرائح تكلفة المخزون، الأساس المزدوج (`استحقاق/نقدي`)، الصرف الفوري `T24`، وتأكيدات الأرصدة الصفرية

- **الملفات:**
  - `supabase/migrations/020_cost_basis_dual_basis_fx_and_context.sql`
  - `supabase/verify/020_verify_cost_basis_dual_basis_and_context.sql`
- **المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`266` جدولاً** (`+6` في `accounting` فقط، `platform_ops = 16` دون زيادة، `0` جداول جديدة في `reporting`) | **`missing_rls = 0` (`266 / 266`)** | **`gl_accounts = 243`** (`+711400`, `+831100`, `+831200` بتكافؤ `1:1` مع الدليل والترجمات الثلاثية و`reporting.dim_gl_account`) | **`21 / 21` حزمة تحقق خضراء (`002`–`020`) = `196` `PASS CHECK`** (`12/12` في `020_verify`) | **`0` صفوف مسرّبة** (`gl_journal_batches = 0` وجميع الجداول الـ `6` الجديدة = `0`).

### أبرز القرارات المعمارية والشرعية (خيار `A` على جميع البنود الـ `4`)
1. **ترقية المشغلات المؤجلة الـ `6` في `accounting` إلى `SECURITY DEFINER`:** `fn_assert_gl_batch_balanced`, `fn_assert_reversed_batch_has_reversal`, `fn_trg_enforce_triple_entry_on_gl`, `fn_trg_gl_batch_post_apply_lineage`, `fn_trg_gl_line_apply_lineage`, `fn_assert_gl_volume_floors` — جميعها بـ `search_path` مثبَّت وسحب التنفيذ من `PUBLIC/anon/authenticated/app_core_runtime`، مما أغلق أخطاء `42501` عند ترحيل `service_role` عبر RPC دون `RESET ROLE`.
2. **أقفال الفترات على مستوى الوحدة (`accounting.gl_module_period_locks`):** تابعة للإقفال الصلب `accounting.gl_closures` ولا يمكن لتذاكر الاستثناء المؤقتة بأربع أعين (`override_expires_at <= 72h`) تجاوز `gl_closures` أبداً. أُضيفت أيضاً أعمدة دورة حياة الحساب (`opened_date`, `closed_date`, `allowed_currencies`) إلى `accounting.gl_accounts`.
3. **شرائح تكلفة المخزون الدقيقة (`gl_inventory_cost_lots` + `gl_inventory_lot_movements`):** تدعم `FIFO` (`141100–141400`) و`WEIGHTED_AVERAGE` (`111100–111500`) و`SPECIFIC_ID` (`142100`) فقط مع حظر `LIFO`/`HIFO` (توافق `PSAK 202`) وحظر البيع على المكشوف (`bai' ma'dum`) و`SelfReduxError`. الحساب بالأعداد الصحيحة (`fn_div_round_half_even` + كنس القرش الأخير عند نفاد الكمية + توزيع العوائد بـ `Hamilton`) مع قفل `cost_booking_method` بعد أول شريحة عبر `trg_gl_acct_guard_lineage_policy`.
4. **لقطات التقييم بالسعر السوقي (`gl_valuation_snapshots`) وتأكيدات الأرصدة الصفرية (`gl_balance_assertions`):** لقطات `MtM` غير قابلة للتعديل وبأربع أعين، تشير منطقياً (دون مفتاح خارجي صاعد) إلى `market_intel.price_quotes` مع عرض حي `reporting.v_inventory_lot_mtm_valuation` (`security_invoker = true`). وتأكيدات الأرصدة بتسامح صفر على مستوى الحساب الفرعي أو الشجرة الفرعية `ltree`.
5. **الأساس المزدوج (`استحقاق/نقدي`) وحسابات الصرف الفوري `T24`:** جدول إضافي فقط `accounting.gl_cash_realization_events` (بلا سطور ظل داخل `gl_journal_lines`) يغذي `reporting.fn_report_profit_and_loss` و`reporting.fn_report_mudharabah_cash_pool` (فتاوى `DSN-MUI 14/2000` و`15/2000`) مع حظر دخول **صندوق الأموال الخيرية (`Dana Kebajikan` — `262100`/`262200`)** ومخصصات `CKPN` (`721100–721400`)، وعكس تلقائي للأحداث عند استدعاء `fn_reverse_gl_batch`. ودالة `fn_post_fcy_settlement_with_fx` (`DSN-MUI 28/2002` تقابض فوري `value_date = posting_date`) تربط `831100`/`831200` بـ `524100` (أرباح) و`711400` (خسائر).
6. **سياق التأثير ودرج القيود (`Before -> Delta -> After`):** دالتا `reporting.fn_get_batch_impact_context` و`reporting.fn_get_journal_by_reference` تعملان بـ `SECURITY INVOKER` مدعومتين بسياسات قراءة مقيدة بالفرع على `gl_journal_lines` و`gl_journal_batches`. *(ملاحظة قانونية: تبقى إشارات المراجع الخارجية مفتوحة المصدر منفصلة عن ملفات المشروع حتى استشارة قانونية.)*

**الحالة الرسمية:** الشريحة **`020` (`Wave 2A-2`)** مُنفَّذة ومُحقَّقة حياً (`21/21` خضراء) — **بانتظار التدقيق الأحمر من `Gemini Carbon (High)` قبل الإقفال الرسمي (`SEAL`)**.

### إغلاق الثغرات الـ `15` في `020b_wave2a2_redteam_double_seal.sql` (مراجعة `dcb9e7a3` — `HOLD 72/100`)
- **الملفات:** `supabase/migrations/020b_wave2a2_redteam_double_seal.sql` و`supabase/verify/020b_verify_wave2a2_double_seal.sql` (مع تنظيف إشارات المراجع الخارجية من تعليقات `020` و`020_verify`).
- **المقاييس الحية بعد `POST_CHECK`:** `18 / 18` مخططاً | **`266` جدولاً** (`0` جداول جديدة، `platform_ops = 16`) | **`missing_rls = 0` (`266 / 266`)** | **`gl_accounts = 243`** | **`22 / 22` حزمة تحقق خضراء (`002`–`020b`) = `204` `PASS CHECK`** (`12/12` في `020_verify`، `8/8` في `020b_verify`) | **`0` صفوف مسرّبة** (`price_quotes = 1` البذرة الأصلية فقط).
- **أبرز ما أُغلق (`5 P0 + 5 P1 + 4 P2 + 1 P3`):**
  - **`P0-01`:** استبدال `LIKE '8%'` في قائمة `Fatwa DSN-MUI 123/2018` البيضاء بحسابات `RAK` المحلية الصريحة فقط (`811100, 811200, 821100, 821200`) لمنع تمرير **صندوق الأموال الخيرية (`Dana Kebajikan` — `262100`)** عبر حسابات الصرف التجاري `831100/831200`.
  - **`P0-02` + `P1-05`:** ترقية `fn_guard_gl_batch_mutation()` لفحص `opened_date`/`closed_date`/`allowed_currencies` و`gl_module_period_locks` عند انتقال `INAU -> POSTED`، وتوحيد مقارنة `btrim()` مع `ERRCODE = '23514'` لمنع الموافقة الذاتية بالمسافات البيضاء.
  - **`P0-03` + `P1-03` + `P1-04` + `P2-04b`:** حذف `SUM` غير المقفول قبل `FOR UPDATE` وإضافة تأكيد `v_rem_qty > 0` وتبديل حلقة `WHILE` بدالة `fn_allocate_rational_hamilton` (`O(N log N)`)، وقفل تطابق `(unit_code, qty_scale_exponent, currency_code)`، وإتاحة `cost_basis_delta_minor <= 0` للكسور الصفرية، ومنع `INSERT` المباشر في `gl_inventory_lot_movements`، وربط عكس دفعات المخزون (`REVERSAL_CANCEL`/`REVERSAL_RESTORE`) تلقائياً بـ `fn_reverse_gl_batch()`.
  - **`P0-04` + `P2-04a`:** إلزام `priced_unit_code = l.unit_code` و`market_intel.fn_source_allowed_for_runtime(source_code)` داخل `v_inventory_lot_mtm_valuation` و`fn_guard_valuation_snapshot()`، مع فهرس فريد لـ `supersedes_snapshot_id` والتحقق من تطابق النطاق و`posted_batch_id`.
  - **`P0-05` + `P1-02`:** عزل `fn_report_mudharabah_cash_pool()` حصرياً على `fund_pool_code IN ('DEPOSIT_POOL','QUASI_EQUITY_POOL')` و`fund_class = 'COMMERCIAL'` واستبعاد `EXPENSE_OR_ATTRIBUTION` (`611100`/`612300`) ومصاريف الديون المضمونة؛ وقفل `accrual_batch_id` `FOR UPDATE` وإعادة التشغيل المتكرر المتماثل ومنع التحقق على الدفعات العكسية في `gl_cash_realization_events`.
  - **`P1-01` + `P2-01..03` + `P3-01`:** إلزام العملة الوظيفية للكيان القانوني و`business_date` المعتمد في `fn_post_fcy_settlement_with_fx`، وإضافة `8` سياسات `RESTRICTIVE` للفاعل النشط و`6` لمنع الفروع المحظورة، وحظر `HEADER` مع `subtree=FALSE`، وتوسيع درج القيود ليشمل طبقات `EXT_*` والعكوس، وتصحيح `before_signed_minor` لمسودات `INAU`، وتفعيل `prior_period_adjustment` عند العكس المؤجل للفترات المقفلة جزئياً، وإزالة الأسماء الخارجية من التعليقات.

**الحالة الرسمية:** الموجة **`2A-2` (`Slices 020 + 020b`) = `SEALED (97/100)`** من **`Gemini Carbon (High)`** (`0` `P0`, `0` `P1`, إغلاق `15/15` بالكامل).

---

## الشريحة `021` (`Wave 2B`): محرك قواعد القرار، عجز وتصفية الرهن (`DSN-MUI 25/2002`)، التمويل المشترك، والتحصيل الشرعي

- **الملفات:**
  - `supabase/migrations/021_wave2b_decision_rules_collateral_cofinancing_collections.sql`
  - `supabase/verify/021_verify_wave2b_rules_collateral_cofin_collections.sql`
  - (تحديث مرونة عدّ الجداول التاريخي من `=` إلى `>=` في `010_verify`, `012_verify`, `020b_verify` فقط.)
- **المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`274` جدولاً** (`+2` في `product_factory`، `+2` في `collateral`، `+4` في `financing`؛ `platform_ops = 16` ثابت؛ `0` جداول جديدة في `reporting`) | **`missing_rls = 0` (`274 / 274`)** | **`gl_accounts = 243`** | **`23 / 23` حزمة تحقق خضراء (`002`–`021`) = `214` `PASS CHECK`** (`10/10` في `021_verify`) | **`0` صفوف مسرّبة** (`price_quotes = 1` البذرة الأصلية).
- **أبرز ما بُني:**
  1. **حوكمة وتقييم قواعد القرار (`product_factory.decision_rule_versions` + `decision_evaluation_traces`):** تحقق `DAG` متكرر، عقدة `inputNode` واحدة بالضبط، توقيع `pg_catalog.sha256`، بوابة فتوى الهيئة الشرعية للقواعد ذات الأثر الشرعي، ومُقيِّم جداول قرار أصلي في PostgreSQL (`FIRST`/`COLLECT`) بسجل تدقيق غير قابل للتعديل.
  2. **عجز الضمانات وتصفية الرهن (`collateral.collateral_shortfalls` + `collateral_liquidations`):** ربط منطقي بالعقود (صفر مفاتيح خارجية صاعدة من `collateral` إلى `financing`)، فحص موثوقية الأسعار عبر `market_intel.fn_source_allowed_for_runtime`، وإلزام شرعي صلب (`DSN-MUI 25/2002` و`26/2002`) برد كامل الفائض للراهن ومنع احتجازه.
  3. **التمويل المشترك الشرعي (`financing.cofinancing_partners` + `contract_cofinancing_splits`):** فرض تقاسم المخاطر (`sharia_risk_sharing_enforced = TRUE`) وسقف حصص `10000 bps` مع دالة `fn_compute_cofinancing_waterfall` بتوزيع **`Hamilton`** الدقيق.
  4. **التحصيل الشرعي ووعود السداد (`financing.collection_cases` + `collection_promises_to_pay`):** تمييز آلي بين **المُعسر (`MUSIR_GENUINE_HARDSHIP` → `tazir_allowed = FALSE` وحظر القفز المباشر للتنفيذ القانوني)** و**المماطل (`MUMATIL_WILLFUL_DELAY` → `tazir_allowed = TRUE`)** مع عرض حي `reporting.v_collection_and_shortfall_radar` (`security_invoker = true`).
  5. **إغلاق الملاحظات الـ `3` غير الحاجبة من تدقيق `020b`:** `NEW-P2-01` (`starts_with` بدل `LIKE`)، `NEW-P2-02` (رسالة `INV_LOT_ALREADY_CONSUMED` النظيفة لعكس `WAC` المختلط)، و`NEW-P3-01` (التحقق من `ledger_code` وعدم العكس لـ `p_batch_id`).

**الحالة الرسمية:** الشريحة **`021` (`Wave 2B`)** مُنفَّذة ومُحقَّقة حياً (`23/23` خضراء) — جاهزة إما للتدقيق الأحمر من `Gemini Carbon (High)` أو للانتقال مباشرةً إلى الشريحة الأخيرة **`Wave 2C` (`Slice 022`: `P10 BI Views` + `P08 UX`)** لإغلاق طبقة قاعدة البيانات بالكامل (قبل `Odoo`).

---

## الشريحة `022` (`Wave 2C`): الطبقة الدلالية للتحليلات (`BI`) وواجهات القيادة والتقارير (آخر شريحة قبل `Odoo`)

- **الملفات:**
  - `supabase/migrations/022_wave2c_bi_semantic_layer_and_ui_views.sql`
  - `supabase/verify/022_verify_wave2c_bi_semantic_and_ui_views.sql`
- **المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`278` جدولاً** (`+4` في `reporting` فقط؛ `platform_ops = 16` ثابت؛ `accounting` و`collateral` دون تعديل) | **`missing_rls = 0` (`278 / 278`)** | **`gl_accounts = 243`** | `bi_semantic_datasets = 6`, `bi_semantic_metrics = 4` | **`24 / 24` حزمة تحقق خضراء (`002`–`022`) = `222` `PASS CHECK`** (`8/8` في `022_verify`) | **`0` صفوف مسرّبة** (`price_quotes = 1` البذرة الأصلية).
- **أبرز ما بُني:**
  1. **الطبقة الدلالية المحكومة (`reporting.bi_semantic_datasets`, `bi_semantic_metrics`, `bi_saved_questions`, `bi_query_execution_audit`):** حظر صلب لخزائن البيانات الشخصية (`staff_pii_vault`, `party_pii_vault`, `party_family_pii_vault`) والمخططات النظامية، اشتراط `security_invoker=true` لكل `VIEW`، التحقق الآلي من الأعمدة الفعلية، فحص `SQLi` وموافقة أربع أعين للتقارير المحفوظة، وسجل تنفيذ غير قابل للتعديل.
  2. **3 عروض واجهة إنتاجية (`security_invoker = true`):** `v_ui_branch_executive_kpis`، و`v_ui_coa_tree_trilingual` (`243` حساباً باللغات الثلاث)، و`v_ui_maker_checker_inbox` (صندوق مهام الأربع أعين الموحّد).
  3. **معاينة آمنة مقيّدة (`reporting.fn_execute_safe_dataset_preview`):** تعمل بـ `SECURITY INVOKER` تحت `FORCE RLS` الكامل مع سقف صفوف إجباري وقائمة معاملات صريحة (`=`, `!=`, `>`, `>=`, `<`, `<=`) والتحقق من الأعمدة من `information_schema.columns`.
  4. **6 مصادر بيانات و4 مؤشرات بنكية وشرعية مزروعة:** تشمل أرصدة التمويل القائمة، عجز الضمانات (`DSN-MUI 25/2002`)، حالات التحصيل المفتوحة، وأرباح/خسائر `MtM` غير المحققة.

**الحالة الرسمية:** اكتملت جميع الشرائح المعمارية قبل `Odoo` (`Slices 001`–`022`، **`24/24` خضراء = `222` `PASS CHECK`**) — خضعت لتدقيق `Gemini Carbon (High)` المدمج (`96e927e1` — `HOLD 74/100`: `2 P0 + 4 P1 + 4 P2 + 1 P3`).

### إغلاق الثغرات الـ `11` في `022b_wave2bc_redteam_double_seal.sql` (مراجعة `96e927e1` — `HOLD 74/100`)
- **الملفات:**
  - `supabase/migrations/022b_wave2bc_redteam_double_seal.sql`
  - `supabase/verify/022b_verify_wave2bc_redteam_double_seal.sql`
- **المقاييس الحية المؤكَّدة بعد `POST_CHECK`:** `18 / 18` مخططاً | **`278` جدولاً** (`0` جداول جديدة؛ `platform_ops = 16` ثابت) | **`missing_rls = 0` (`278 / 278`)** | **`illegal_upward_fks = 0`** | **`gl_accounts = 243`** | `bi_semantic_datasets = 6`, `bi_semantic_metrics = 4`, `price_quotes = 1` | **`25 / 25` حزمة تحقق خضراء (`002`–`022b`) = `228` `PASS CHECK`** (`6/6` في `022b_verify`) | **`0` صفوف مسرّبة**.
- **أبرز ما أُغلق (`2 P0 + 4 P1 + 4 P2 + 1 P3`):**
  - **`P0-01`:** عزل الفروع و`DENY OFFICE` داخل `reporting.v_ui_branch_executive_kpis` و`reporting.v_ui_maker_checker_inbox` عبر `security_iam.fn_actor_can_access_office` و`accounting.fn_gl_batch_inbox_visible` (بما يشمل دفعات `INAU` متعددة الفروع ومسودات قواعد القرار على `HO-00`).
  - **`P0-02` + `P2-02`:** سد تجاوز قيمة JSON `'null'` والمصفوفات في `product_factory.fn_evaluate_decision_table`، التحقق الصارم من الأنواع (`number`/`array`) ومن نافذة السريان (`effective_from`/`effective_to`) وفق تاريخ العمل الرسمي، فرض تفرّد معرّفات العقد وحظر الحواف المعلقة وسقف عمق `128`، وتجميد `checker_id`/`published_at`/`effective_from` بعد النشر.
  - **`P1-01` + `P2-01`:** إغلاق الفشل المفتوح في `allowed_roles` داخل `reporting.fn_execute_safe_dataset_preview` (عبر `security_iam.fn_actor_has_active_role`)، توسيع حظر بيانات `party` الشخصية والتحقق من `FORCE RLS` و`security_invoker=true|on|1` داخل `fn_guard_bi_semantic_dataset`، تصحيح دلالات `IS NULL`/`IS NOT NULL`، تجميد الأسئلة المحفوظة المنشورة، وإضافة سياسة `RESTRICTIVE p_restrict_deny_office` على `reporting.bi_saved_questions`.
  - **`P1-02` + `P3-01a`:** إضافة `chk_cs_cured_amounts`، `uq_col_sf_single_active`، و`uq_col_liq_single_asset`؛ تشديد التحقق من تطابق الفرع/العملة/الملكية أو الربط الفعلي وحالة الضمان وعملة التسعير في `collateral_shortfalls` و`collateral_liquidations` مع ربط `gl_batch_ref` بـ `BASE_0L` `POSTED`.
  - **`P1-03` + `P2-03c`:** تحديث `chk_ccs_bps_sum` إلى `<= 10000` ومزامنة `bank_share_bps` آلياً عبر `trg_ccs_sync_bank_bps` في العقود متعددة الشركاء، فرض FSM وتجميد ما بعد `DRAFT`، حظر الشركاء غير النشطين أو مختلفي الولاية القضائية، والتحقق من وجود العقد في `fn_compute_cofinancing_waterfall`.
  - **`P1-04` + `P2-03a/b` + `P3-01b/c`:** حماية **المُعسر (`MUSIR_GENUINE_HARDSHIP`)** عند الإدخال المباشر وعند التعديل المفرد نحو `MUMATIL_WILLFUL_DELAY + LEGAL_LIQUIDATION` دون `HARDSHIP_REVIEW`، إضافة `chk_ptp_partial_paid` و`chk_cc_closed_status_sync`، استخدام `fn_current_business_date`، التحقق من نشاط الموظف المسند، وقصر `p_cofinancing_partners_select` على النشطين ومسودات `decision_rule_versions` على `HO-00`.
  - **`P2-04`:** فصل تحقق `p_batch_id` عن فرع `IF p_line_id IS NOT NULL` داخل `accounting.fn_book_inventory_lot_movement` (مع تحقق `office_code`)، وإضافة الحالة المتناظرة `(rem_qty > 0 AND rem_cost = 0)` لمنع تبقّي شرائح `WAC` بلا تكلفة عند العكس داخل `accounting.fn_reverse_gl_batch`.

**الحالة الرسمية:** الشريحة **`022b`** مُنفَّذة ومُحقَّقة حياً (`25/25` خضراء = `228` `PASS CHECK`) — **بانتظار إعادة التحقق النهائي من `Gemini Carbon (High)` (`96e927e1`) لإصدار الختم النهائي (`SEAL`) لقاعدة البيانات الكاملة قبل `Odoo`**.
