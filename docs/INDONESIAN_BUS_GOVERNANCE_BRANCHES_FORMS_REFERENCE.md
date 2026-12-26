# المرجع التنظيمي والمعماري للبنك الشرعي الإندونيسي (`BUS`) — Bank Syariah Simulator (BSS)

> **الغرض من هذا الملف:** توثيق الحقيقة المرجعية المعتمدة لبناء قاعدة بيانات **PostgreSQL 17** حقيقية (عبر Supabase) للبنك الشرعي الإندونيسي (`BUS`) — بعيداً عن الاختصارات المشوّهة في النموذج الأولي القديم.
> **القاعدة الذهبية:** كل مبدأ تنظيمي أو دور وظيفي أو نموذج تعاقدي موثّق هنا يُترجم لاحقاً إلى **جداول وقيود (`CHECK` / `FK` / `TRIGGER` / `RLS`)** داخل قاعدة البيانات نفسها، وليس مجرد أزرار في الواجهة.

---

## 1. المصادر التنظيمية الرسمية (`OJK` / `POJK` / `DSN-MUI` / `PSAK 401–407`)

| المرجع التنظيمي | الموضوع | الأثر المباشر على تصميم قاعدة البيانات | المصدر الرسمي |
| :--- | :--- | :--- | :--- |
| **`UU P2SK No. 4 Tahun 2023`** | قانون تطوير وتعزيز القطاع المالي في إندونيسيا | رفع مكانة **`DPS`** (`Dewan Pengawas Syariah`) لتكون موازية لمجلس الإدارة والمفوضين. | `ojk.go.id` |
| **`POJK No. 2 Tahun 2024`** | تطبيق الحوكمة الشرعية في `BUS` و`UUS` (*Tata Kelola Syariah*) | 5 ركائز إلزامية: (1) `DPS`، (2) الامتثال الشرعي (`Kepatuhan Syariah`)، (3) إدارة المخاطر الشرعية، (4) التدقيق الداخلي الشرعي (`AIS`)، (5) المراجعة الخارجية للحوكمة الشرعية. **شرط إلزامي:** موافقة ورأي `DPS` (`Opini Syariah`) قبل إطلاق أي منتج جديد! وتفرض `OJK` عقوبات تشمل **حظر إصدار منتجات جديدة** عند المخالفة، كما تلتزم `DPS` بتقارير نصف سنوية لـ `OJK`. | `bpk.go.id` · `ojk.go.id` · `pasal.id` · `spplaw.id` |
| **`POJK No. 17 Tahun 2023`** | تطبيق الحوكمة للبنوك العامة (بديلة `POJK 55/POJK.03/2016`) | ترسيخ مبادئ **TARIF** (*Transparency, Accountability, Responsibility, Independency, Fairness*) و**خطوط الدفاع الثلاثة** (*Compliance*, *Risk Management*, *SKAI*) وسقوف **`BWMP`** (*Batas Wewenang Memutus Pembiayaan*). | `peraturan.go.id` · `ojk.go.id` |
| **`PSAK 401–407`** *(سابقاً 101–107)* | معايير المحاسبة المالية الإسلامية الإندونيسية | `PSAK 401` (العرض والقوائم)، `PSAK 402` (المرابحة)، `PSAK 403` (السلام)، `PSAK 404` (الاستصناع)، `PSAK 405` (المضاربة)، `PSAK 406` (المشاركة)، `PSAK 407` (الإجارة). **صفر `FLOAT`** — `BIGINT` / `NUMERIC` دقيق. | `iaiglobal.or.id` |
| **فتاوى `DSN-MUI`** | المرجعية الشرعية للعقود | `04/DSN-MUI/IV/2000` (المرابحة)، `05/DSN-MUI/IV/2000` (السلام)، `10/DSN-MUI/IV/2000` (الوكالة)، `15/DSN-MUI/IX/2000` (مبادئ توزيع الأرباح)، `111/DSN-MUI/IX/2017` (المرابحة المحدّثة وضابط التملّك). | `dsnmui.or.id` |
| **شبكة فروع `BSI` مالانج رايا** | العناوين والهيكل الفعلي لفروع مالانج | التحقق الميداني من فروع `KC` و`KCP` في مالانج وكوتا باتو وكيبانجين. | `bankbsi.co.id` |
| **مقارنة الأنظمة المصرفية الأساسية** | `Temenos T24 (Transact)` مقابل `Apache Fineract` | الاسترشاد بمفاهيم `T24` العالمية مع الاعتماد العملي على مخططات `Fineract` مفتوحة المصدر (`Apache 2.0`). | `temenos.com` · `fineract.apache.org` |

> **ملاحظة مقارنة مع البروتوتايب القديم:** النموذج الأولي (`src/components/bss/bss-directory.ts`) ضغط **14 دوراً** في 5 أدوار خام فقط، وجعل `DPS` مجرد قارئ (`auditor_nina`) بلا سلطة اعتماد منتجات، وأخفى دور `IT_ADMIN` تماماً، وضغط **6 فروع** في 3 معرّفات فقط. **هذا المرجع يُلغي هذا الاختصار تماماً في قاعدة بياناتنا الجديدة.**

---

## 2. مصفوفة الأدوار الحقيقية الكاملة للبنك الشرعي الإندونيسي (`BUS` — 17 دوراً)

تم تصميم المصفوفة التالية وفق **خطوط الدفاع الثلاثة** (`POJK 17/2023`) و**الحوكمة الشرعية** (`POJK 2/2024`) و**فصل المهام (`Segregation of Duties`)** في معايير البنوك الحقيقية:

| # | الرمز (`role_code`) | المسمى الإندونيسي / البنكي | خط الدفاع | الصلاحيات الأساسية في النظام | **المحظورات الصارمة داخل قاعدة البيانات (DB Guards)** |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 1 | `AO` | *Account Officer / Funding Officer (`AO/FO`)* | `1st Line · Business` | إدخال طلب التمويل (`Formulir Permohonan`)، جمع مستندات العميل، تحليل مبدئي، رفع `Proposal Pembiayaan` كمسودة (`DRAFT/INAU`). | ❌ ممنوع اعتماد تمويله بنفسه، ❌ ممنوع صرف الكاش، ❌ ممنوع ترحيل قيود GL يدوية. |
| 2 | `CS` | *Customer Service* | `1st Line · Front Office` | إنشاء وتعديل ملف العميل (`CIF / KYC / CDD`)، فتح طلبات حسابات الودائع والتوفير (`Wadiah/Mudharabah`)، تسجيل الشكاوى. | ❌ ممنوع تنفيذ عمليات الخزينة النقدية (`Teller`)، ❌ ممنوع تعديل عقود التمويل المعتمدة. |
| 3 | `TLR` | *Teller / Layanan Kas* | `1st Line · Front Cash` | الإيداع والسحب النقدي وسداد الأقساط **فقط داخل وردية مفتوحة** (`cashier_shift` نشطة وسقف نقدي محدد). | ❌ ممنوع التجاوز خارج سقف الوردية أو بعد إغلاقها، ❌ ممنوع فتح عميل جديد أو اعتماد تمويل. |
| 4 | `HT` | *Head Teller / Penyelia Kas* | `1st Line · Cash Lead` | اعتماد حركات الكاش التي تتجاوز سقف الـ `Teller`، إدارة عهدة الخزينة (`Khazanah`)، إقفال ومطابقة النقد اليومي للفرع. | ❌ ممنوع اعتماد عملياته الذاتية (`maker_id <> checker_id`)، ❌ ممنوع اعتماد التمويل. |
| 5 | `BOSM` | *Branch Operations & Service Manager* | `1st Line · Ops Control` | الإشراف على `CS/Teller/ADK`، الحيازة المزدوجة للخزينة (*dual custody*)، اعتماد الحركات التشغيلية، إغلاق اليوم (`EOD/COB`). | ❌ ممنوع تجاوز `BWMP` للتمويل التجاري، ❌ ممنوع تعطيل سجل التدقيق. |
| 6 | `ADK` | *Administrasi Pembiayaan & Legal / Taksasi* | `Support · Pre-Droping` | التحقق القانوني من المستندات (`SHM/SHGB/PBB/IMB`)، توثيق تقارير التقييم (`LPA`)، إدارة الضمانات و**بوابة ما قبل الصرف (`SP3 / PPAT / Hak Tanggungan`)**. | ❌ ممنوع صرف التمويل قبل استكمال شروط `ADK` القانونية والشرعية (`Qabd`!). |
| 7 | `APPRAISER` | *Penilai Agunan (Internal / KJPP)* | `Support · Valuation` | إدخال تقرير تقييم الضمان (`LPA`) وبيانات المقارنات السوقية (`≥ 2 Pembanding`) وحساب `Nilai Pasar` و`Nilai Likuidasi`. | ❌ ممنوع مراجعة واعتماد تقريره بنفسه (`penilai_id <> pemeriksa_id` — مبدأ 4 عيون!). |
| 8 | `BO` | *Back Office (CBS / Non-Cash)* | `1st Line · Non-Cash` | تنفيذ المقاصة (`BI-FAST/RTGS`)، التسويات غير النقدية، تنفيذ صرف التمويل (`Droping`) **بعد اكتمال موافقة اللجنة وبوابة `ADK`**. | ❌ ممنوع الصرف بدون موافقة لجنة التمويل وشروط `ADK`، ❌ ممنوع اعتماد قيده الذاتي. |
| 9 | `SBM` | *Sub-Branch Manager (`Pemimpin KCP`)* | `1st Line · KCP Lead` | رئاسة لجنة التمويل على مستوى `KCP` واعتماد التمويلات **ضمن سقف `BWMP Tier 2`** وتصعيد ما يتجاوزه إلى `KC`. | ❌ ممنوع اعتماد مبلغ يتجاوز `bwmp_limit` لفرعه، ❌ ممنوع رؤية/تعديل فروع أخرى غير فرعه (`RLS`). |
| 10 | `BM` | *Branch Manager (`Kepala Cabang / KC`)* | `1st Line · KC Lead` | رئاسة لجنة التمويل على مستوى `KC` وفروع `KCP` التابعة له ضمن سقف **`BWMP Tier 3`** ومتابعة مؤشرات `NPF`. | ❌ ممنوع اعتماد مبلغ يتجاوز سقف `Tier 3` أو طلب أنشأه بنفسه، ❌ ممنوع تعديل إعدادات `GL` الأساسية. |
| 11 | `COL` | *Collection & Remedial Officer* | `Asset Quality` | متابعة التأخيرات (`DPD` / `Kol 1–5`)، إصدار إنذارات `SP 1/2/3`، رفع مقترحات إعادة الجدولة الشرعية (`Restrukturisasi`). | ❌ ممنوع شطب مديونية أو منح `Ibra'` نهائي دون موافقة صاحب الصلاحية. |
| 12 | `RISK` | *Manajemen Risiko / Analis Pembiayaan* | `2nd Line · Risk` | تقديم الرأي الائتماني المستقل (`5C`, `SLIK OJK`, `DSR`, `LTV/FTV`, `CCR`) ومراقبة مخاطر التمويل والسيولة والمخاطر الشرعية. | ❌ ممنوع إدخال طلبات البيع (`AO`) أو تنفيذ صرف نقدي (`SoD` صارم). |
| 13 | `COMPLIANCE` | *Kepatuhan & Kepatuhan Syariah (`RBC`)* | `2nd Line · Compliance` | مراقبة الامتثال للوائح `OJK/POJK` والامتثال الشرعي والفروع الإقليمية ومراجعة الاستثناءات. | ❌ قراءة وتحقق وإبداء رأي/تجميد فقط — ممنوع ترحيل قيود أو صرف أموال. |
| 14 | `TREASURY` | *Treasury / ALCO* | `1st/2nd Line · Liquidity` | إدارة السيولة بين الفروع والمقر الرئيسي، توزيع صناديق الاستثمار المشتركة (`Mudharabah Pools` / `Nisbah`) وتقييم أسعار التحويل. | ❌ ممنوع اعتماد صفقاته الذاتية (`4-Eyes`). |
| 15 | `SKAI` | *Satuan Kerja Audit Intern + Audit Intern Syariah (`AIS`)* | `3rd Line · Audit` | تدقيق شامل مستقل على **كامل الفروع**، فحص سلسلة التجزئة (`Hash Chain`)، التحقق من فصل المهام والامتثال الشرعي (`POJK 1/2019` و`POJK 2/2024`). | ❌ **قراءة فقط 100% (`Read-Only`)** — ممنوع `INSERT/UPDATE/DELETE` على أي جدول تشغيلي أو مالي! |
| 16 | `DPS` | *Dewan Pengawas Syariah (≥ 3 أعضاء)* | `Board · Shariah` | **سلطة الموافقة الشرعية (`Opini Syariah` + رقم الفتوى)** قبل تفعيل أي منتج جديد أو تعديل صيغة عقد (`POJK 2/2024`)، + الرقابة الشهرية والتقارير النصف سنوية لـ `OJK`. | ❌ ممنوع تنفيذ حركات كاش أو تمويل يومي؛ دوره حوكمة وموافقة شرعية على مستوى المنتج/العقد والمراجعة. |
| 17 | `IT_ADMIN` | *IT Core Banking / Security Administrator* | `Technology · Segregated` | إدارة المستخدمين، تعيين الأدوار، إعدادات النظام التقنية والتكامل والنسخ الاحتياطي وتفعيل التحديثات. | ❌ **محظور برمجياً في قاعدة البيانات (`SoD`):** ممنوع إدخال أو اعتماد قيود مالية يدوية، ممنوع صرف كاش، ممنوع اعتماد تمويل، ممنوع حذف سجل المراجعة (`Audit Log`). |

---

## 3. الهيكل الهرمي لفروع مالانج رايا الحقيقية (وفق `bankbsi.co.id`)

| المستوى (`depth`) | الرمز المقترح | اسم الفرع الحقيقي | العنوان الفعلي (المرجع) | نطاق الرؤية (`RLS`) | ملاحظة `BWMP` |
| :-: | :--- | :--- | :--- | :--- | :--- |
| `0` | `KP-AREA-MLG` | Kantor Area / Pusat (للإشراف) | نطاق المقر الرئيسي والإشراف الإقليمي (`SKAI`, `DPS`, `RBC`, `IT_ADMIN`) | `INSTITUTION_WIDE` (كل الفروع) | `Tier 4` (Komite Pusat) |
| `1` | `KC-MLG-SUPRAPTO` | **BSI KC Malang Suprapto** *(الفرع الرئيسي)* | Jl. Jaksa Agung Suprapto No. 48, Kel. Rampal Celaket, Kec. Klojen, Kota Malang | `OFFICE_SUBTREE` (فرعه + كل الـ `KCP` التابعة له) | `Tier 3` |
| `2` | `KCP-MLG-SOETTA` | **BSI KCP Malang Soekarno Hatta (Soetta)** | Ruko Taman Niaga Kav. 12, 15–17, Jl. Soekarno Hatta, Kel. Jatimulyo, Kec. Lowokwaru | `EXACT_OFFICE` | `Tier 2` |
| `2` | `KCP-MLG-SUTOYO` | **BSI KCP Malang Sutoyo** | Jl. Letjen Sutoyo No. 77B, Kec. Lowokwaru, Kota Malang | `EXACT_OFFICE` | `Tier 2` |
| `2` | `KCP-MLG-PASAR-BESAR` | **BSI KCP Malang Pasar Besar** | Jl. Pasar Besar No. 138, Kel. Sukoharjo, Kec. Klojen, Kota Malang | `EXACT_OFFICE` | `Tier 2` |
| `2` | `KCP-MLG-KAWI` | **BSI KCP Malang Kawi / Tenes** | منطقة Kawi/Tenes, Kec. Klojen, Kota Malang *(تأكد من العنوان الحالي في `bankbsi.co.id` عند الإطلاق)* | `EXACT_OFFICE` | `Tier 2` |
| `2` | `KCP-BATU-DIPO` | **BSI KCP Batu Diponegoro** | Jl. Diponegoro No. 8, Kel. Sisir, Kec. Batu, Kota Batu | `EXACT_OFFICE` | `Tier 2` *(مناسب جداً لطاولة السلم الزراعي!)* |
| `2` | `KCP-MLG-KEPANJEN-1` | **BSI KCP Malang Kepanjen 1** | Jl. Ahmad Yani No. 103 B, Kel. Ardirejo, Kec. Kepanjen, Kab. Malang | `EXACT_OFFICE` | `Tier 2` |

*(فروع إضافية حقيقية في مالانج رايا يمكن إضافتها ديناميكياً في الجدول لاحقاً دون تعديل الكود: `Sengkaling`, `Sawojajar`, `Singosari`, `Lawang`, `Turen`, `Gondanglegi`).*

---

## 4. مرجعية `Temenos T24 (Transact)` مقارنةً بـ `Apache Fineract`

| الجانب | `Temenos T24 / Transact` | `Apache Fineract` | كيف نُطبّقه في قاعدة بياناتنا (`PostgreSQL 17`) |
| :--- | :--- | :--- | :--- |
| الترخيص | مغلق المصدر وتجاري (`Proprietary`) | مفتوح المصدر (`Apache 2.0`) | كود مفتوح 100% مملوك للمشروع |
| دورة حياة المعاملة | `INAU` ← `LIVE` ← `RNAU` ← `REVE` مع `INPUTTER ≠ AUTHORISER` | `CommandSource` + Maker-Checker | **حالة صريحة + قيد `CHECK (maker_id <> checker_id)`** داخل PostgreSQL |
| دفتر الأستاذ | `STMT.ENTRY` / `CATEG.ENTRY` غير قابل للتعديل | `acc_gl_journal_entry` (مع عيوب رصيد قابل للتعديل نُعالجها!) | **جدول قيود `Append-Only`** بـ `TRIGGER` يمنع `UPDATE` و`DELETE` |
| تصميم المنتجات | `Arrangement Architecture (AA)` | جداول منتجات منفصلة (`m_product_*`) | نموذج منتجات مرن مرتبط **إلزامياً** بموافقة `DPS` (`opini_syariah_id`) |
| إغلاق اليوم | `COB` (*Close of Business*) | `Loan COB` (الوحدة 03) | `business_date` مستقل عن تاريخ السيرفر + قفل/إغلاق يومي |
| حدود الاعتماد | مصفوفة تفويض وصلاحيات مالية | صلاحيات عامة بدون `BWMP` هرمي جاهز | جدول `bwmp_limits` مربوط بـ `role_code` و`office_id` |

> **ملاحظة مهمة:** يوجد `Temenos Developer Portal / Sandbox` للعامة كمصدر تعلّم إضافي لـ Open APIs، لكن وثائقه العميقة محجوبة لعملاء البنوك (`Temenos BaseCamp`).

---

## 5. تشريح النماذج البنكية الثلاثة الحقيقية من مشرف المشروع (`PPR Murabahah End-to-End`)

تُثبت هذه النماذج الأكاديمية المستلهمة من الواقع البنكي الإندونيسي **فجوة ضخمة لا توجد افتراضياً في `Apache Fineract`** (وهي دورة ما قبل الصرف والتحليل الائتماني الكاملة للتمويل العقاري الإسلامي `PPR Murabahah`):

### النموذج 1: `Formulir Permohonan Pembiayaan` (5 صفحات — الأقسام `A` إلى `M`)
- **الأقسام:**
  - `A`: بيانات الطلب (رقم التطبيق، التاريخ، الفرع، الموظف/AO، نوع التمويل، الغرض، المبلغ، المدة بالأشهر/السنوات).
  - `B`: البيانات الشخصية (`NIK/KTP`, `NPWP`, تاريخ الميلاد، الحالة الاجتماعية، **اسم الأم `Nama Ibu Kandung`** — حقل تحقق أمني إندونيسي كلاسيكي!، العنوان التفصيلي `RT/RW/Kelurahan/Kecamatan`، مدة السكن).
  - `C`: بيانات الزوج/الزوجة (**إلزامية عند الزواج** + الدخل + **إقرار علم وموافقة الزوج/ة**).
  - `D`: جهة اتصال طوارئ من **خارج المنزل** (*tidak serumah*).
  - `E`: بيانات العمل أو النشاط التجاري (حكومي/خاص/حر، المدة، اسم ورقم المدير المباشر للتحقق).
  - `F`: الدخل والمصروفات الشهرية (`Total Penghasilan Keluarga`, `Total Pengeluaran`, `Jumlah Tanggungan`, **`Sisa Penghasilan Sebelum Angsuran`**).
  - `G`: جدول الالتزامات/التمويلات القائمة في بنوك أخرى + سجل التعثر.
  - `H`: بيانات السلعة/الأصل المطلوب (البائع/المطور، العنوان، السعر، الدفعة المقدمة `DP`, مبلغ التمويل).
  - `I`: العقد الشرعي المقترح (`Murabahah`, `Ijarah`, `Musyarakah`, `Mudharabah`).
  - `J`: البيانات الأولية للضمان (`SHM/BPKB/Deposito`).
  - `K`: قائمة التحقق من المستندات المرفقة (9 مستندات: `KTP`, `KK`, `NPWP`, `Buku Nikah`, `Slip Gaji`, `Rekening Koran`, `Surat Kerja`, `Dokumen Objek`, `Dokumen Agunan`).
  - `L`: إقرار وتوقيع مقدم الطلب **والزوج/ة** (عند الزواج).
  - `M`: قسم التحقق المبدئي للموظف (`Kelengkapan`, `Kesesuaian`, `LTV`, `CR`, التوصية المبدئية).

### النموذج 2: `Formulir Penilaian Agunan / LPA (Taksasi)` (صفحتان — الأقسام `A` إلى `K`)
- **الأقسام:**
  - `A–B`: هوية المهمة والأصل + الإحداثيات (`lat/lng`) + **اسم المالك في الصك** vs **المستحوذ الفعلي** + علاقته بالعميل!
  - `C`: فحص قانونية الصك (`SHM/SHGB`, `PBB`, `IMB`, مطابقة المساحة، الملاحظات القانونية وما يلزم قبل الصرف مثل `balik nama` عبر `PPAT`).
  - `D`: **الحدود الأربع للأرض** (شمال/جنوب/شرق/غرب) + **مساحة الصك مقابل المساحة المقاسة ميدانياً (`selisih luas`)** + شكل وميل وطبيعة الأرض (معرضة للغرق/الانهيار؟).
  - `E`: تحليل الموقع والبيئة (8 مؤشرات: الطريق، السوق، المدرسة، المواصلات، الصحة، الكهرباء/الماء، الأمن، خطر الفيضانات + عرض الشارع).
  - `F`: الفحص الإنشائي للمبنى (8 مكونات: الأساسات، الجدران، الأبواب، الأرضية، السقف، الكهرباء/الماء، السور + عمر المبنى).
  - `G`: **بيانات المقارنات السوقية (`≥ 2 Pembanding`)** مع التمييز بين **سعر العرض وسعر الصفقة الفعلية** وتاريخ المصدر!
  - `H`: **معادلات التقييم (قابلة للبرمجة في PostgreSQL!):**
    - `Nilai Pasar Indikatif = Estimasi Tanah + Estimasi Bangunan ± Penyesuaian`
    - `Nilai Likuidasi = Nilai Pasar × (1 - Haircut)` *(مثال الحالة: `80% × Rp 700.000.000 = Rp 560.000.000` بسبب خصم `20%`)*
  - `I`: **6 مرفقات توثيقية** (صور الواجهة، الجوانب، الداخل، الشارع، الحدود، ونسخة المستندات).
  - `J–K`: الخلاصة والتوصية + **مبدأ 4 عيون:** توقيع **`PENILAI`** ≠ توقيع **`PEMERIKSA`**.

### النموذج 3: `Proposal Pembiayaan & Keputusan Komite Pembiayaan` (3 صفحات — 12 قسماً)
- **التحليلات السبع (الأقسام `4–10`):** القانوني (`Yuridis`)، الشخصية والإدارة (`Karakter`)، الفني (`Teknis`)، التسويقي (`Pemasaran`)، **المالي (`DSR`)**، الأصل (`Objek / DP / LTV`)، والضمان (`Agunan / CCR`).
- **المؤشرات المحسوبة في حالة مالانج الحقيقية (أحمد فوزي هدايت — `SHM 4829`):**
  - `DSR = (Total Kewajiban B ÷ Total Penghasilan Bersih A) × 100%` → `(5.057.723,12 ÷ 12.700.000) × 100% = 39.82%` **(≤ سقف `40%` ✅)**
  - `LTV = 490.000.000 ÷ 700.000.000 = 70%` (`DP = 30%`)
  - `CCR = Nilai Likuidasi ÷ Pokok Pembiayaan × 100%` → `560.000.000 ÷ 490.000.000 = 114.29%`
- **القسم 11 — هيكل عقد المرابحة (`A/B/C`):**
  - `A`: ثمن الشراء (`Rp 700.000.000`)
  - `B`: الدفعة المقدمة (`Rp 210.000.000`)
  - `Pokok (A - B)`: أصل التمويل (`Rp 490.000.000`)
  - `C`: هامش المرابحة (`Rp 723.853.549,43`)
  - `Harga Jual (A + C)`: إجمالي سعر البيع (`Rp 1.423.853.549,43`) — ملاحظة تدقيق: **المتبقى بعد الدفعة المقدمة** `Rp 1.213.853.549,43` ÷ `240` شهراً = `Rp 5.057.723,12` شهرياً.
- **القسم 12 — قرار لجنة التمويل وشروط ما قبل الصرف (`Covenants`):**
  - القرار: `Disetujui / Disetujui Bersyarat / Ditunda / Ditolak`
  - شروط ما قبل الصرف (`ADK Gate`): التحقق من **أصل `SHM 4829`** + **رهن `Hak Tanggungan`** + **عقد البيع الرسمي عبر `PPAT`**.
  - **اعتماد 6 عيون (3 توقيعات مستقلة إلزامية):** `Account Officer (Penyusun)` ← `Pemeriksa` ← `Komite / Pejabat Pemutus`.

### درس هندسي حي اكتشفناه فوراً في النماذج الثلاثة المرفقة (لماذا نحمي القواعد في PostgreSQL!):
1. **تناقض 1 (مبلغ الطلب vs مبلغ التمويل):** الصفحة 1 من نموذج الطلب كتبت `Rp 700.000.000` بينما الصفحة 3 والـ `Proposal` اعتمدا `Rp 490.000.000` (بعد خصم دفعة `30%`). في قاعدة البيانات نُفرّق صراحةً بين عمود **`harga_perolehan_asset`** (`700M`) و**`dp_nasabah`** (`210M`) و**`pokok_pembiayaan`** (`490M`) مع قيد `CHECK (pokok_pembiayaan = harga_perolehan_asset - dp_nasabah)`!
2. **تناقض 2 (مالك الضمان وقيمته التقديرية):** الصفحة 4 من الطلب سجّلت المالك باسم العميل (`Ahmad Fauzi`) والقيمة التقديرية `Rp 900.000.000`، بينما أثبت تقرير `LPA` أن المالك القانوني الحالي في `SHM 4829` لا يزال البائع (`H. Bambang Suryanto`) والقيمة السوقية الفعلية `Rp 700.000.000` (وقيمة التصفية `Rp 560.000.000`). **في نظام حقيقي:** يُحظر حساب `CCR` من تقدير العميل في الاستمارة — بل يُجبر المحرك على القراءة حصراً من جدول `collateral_appraisals` المعتمد من `PENILAI` و`PEMERIKSA`!

### نماذج وعقود إضافية سنبحثها أونلاين ونضيفها لاحقاً مع وحداتها:
- `SP3` (*Surat Persetujuan Prinsip Pembiayaan* — خطاب الموافقة المبدئية وشروطه).
- `Akad Murabahah` + `Akad Wakalah bil Ujrah` + `BAST` (*Berita Acara Serah Terima* — إثبات القبض الشرعي `Qabd`!).
- `Formulir Pembukaan Rekening` (Wadiah / Mudharabah) + نموذج `KYC / CDD / EDD / APUPPT`.
- `Slip Setoran / Penarikan Teller` و`Berita Acara Tutup Kas / Vault Dual Custody`.
- `Surat Peringatan SP 1 / SP 2 / SP 3` و`Formulir Restrukturisasi`.
