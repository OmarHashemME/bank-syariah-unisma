# دليل النشر الأونلاين: `Google AI Studio` / `Cloud Run` + `Supabase PostgreSQL 16` + `Stitch Loop`

> **الخلاصة الأهم:** المشروع **`BSS_Odoo19_Malang_Edition` يعمل بالفعل بقاعدة بيانات أونلاين الآن!** وهو متصل مباشرةً بـ **Google Cloud Firestore** (`bank-syariah` — استجابة `325ms`) ومجهّز بإعداد `output: "standalone"` في `next.config.ts` للنشر الفوري أونلاين.

---

## 1. قائمة النشر على `Google AI Studio` أو `Google Cloud Run` (يعمل فوراً أونلاين)
عند رفع المجلد `BSS_Odoo19_Malang_Edition` إلى AI Studio أو نشره على Cloud Run، اضبط **نفس المتغيرات الخمسة** الموجودة في `.env.local` (دون لصق قيمها داخل أي مستودع Git):
1. `FIREBASE_PROJECT_ID`
2. `FIREBASE_DATABASE_ID`
3. `FIREBASE_SERVICE_ACCOUNT_KEY`
4. `DEMO_COOKIE_SECRET`
5. `ENABLE_DEMO_SWITCHER` (`true` للعرض الجامعي حتى يعمل التبديل بين الأدوار والفروع)

> **حظر أمني:** لا ترفع `.env.local` أبداً إلى GitHub أو داخل ملف ZIP عام. استخدم شاشة Secrets / Environment Variables في المنصة نفسها.

---

## 2. تجهيز قاعدة `Supabase PostgreSQL 16` الموحّدة أونلاين (3 خطوات — 60 ثانية)
لمنصة الجيل الثاني (`BSS` + `Apache Fineract R01_v2` + `Odoo 20 CE` بـ 52 جدولاً و6 حراس SQL):
1. افتح [supabase.com](https://supabase.com) → **New Project** (اختر منطقة قريبة من إندونيسيا: `Singapore / ap-southeast-1`).
2. من القائمة الجانبية افتح **SQL Editor** → **New Query** → الصق كامل محتوى الملف الواحد:
   - **`supabase/ONE_CLICK_SUPABASE_SCHEMA.sql`** ثم اضغط **Run**.
3. للتحقق الآلي الفوري من جميع الـ 6 حراس (توازن القيد، `Append-Only`، تملّك البضاعة قبل المرابحة، `4-Eyes`، منع تداخل ورديات الصراف):
   - الصق وشغّل **`supabase/verify/00_verify_sql_invariants.sql`** → يجب أن ترى رسالة `ALL 6 SQL INVARIANT GUARDS PASSED!`.

---

## 3. تغذية `Stitch Loop` الآن (حتى قبل ربط GitHub!)
بما أن **Google Stitch Design** متصل بالفعل في إعداداتك (`Workspace Settings`), يمكنك فوراً:
1. افتح `Context` → `Files` في لوحة `Bank Syariah Unisma` وارفع الملفين التاليين:
   - `docs/blueprint/01_UNIFIED_POSTGRESQL16_FINERACT_ODOO_BLUEPRINT.md`
   - `MIZAN_ODOO_UI_BLUEPRINT/01_DESIGN_TOKENS.json`
2. *(بعد عرض الدكتور غداً)*: نفّذ `T-01` (تثبيت `Git` ورفع المستودع إلى GitHub)، ثم اضغط **`+ Add Repository`** / **`Connect GitHub`** في Stitch Loop ليبدأ فحص الكود الفعلي بدلاً من اقتراحات القالب القديم.
