# Stitch Loop Integration Handoff — `Bank Syariah Unisma`

> **حالة الالتقاط:** تم التوثيق مباشرة من لقطة شاشة المستخدم الفعلية (`2026-12-20`) لأن واجهة Stitch Loop تُعرض داخل إطار `cross-origin iframe` (`jules-web.uc.r.appspot.com`) لا يستطيع وكيل المتصفح قراءة DOM داخله لأسباب أمنية.

## 1. هوية المساحة
- **Workspace Name:** `Bank Syariah Unisma`
- **URL:** `https://stitch.google.com/loop/omar-hashim-md/bank-syariah-unisma/loops`
- **Top Navigation Tabs:** `Loops` · `Context` · `Skills`
- **Codebase Status:** **غير مرتبط بـ GitHub بعد** (`Loop needs more context · Connect your codebase -> Connect GitHub`).

## 2. الحلقات الظاهرة حالياً (`Loops` Overview)
1. **`Ensure Web Accessibility`**
   - Baseline Score: `31` · `7 Suggestions` (`0 In progress`, `0 Ready`)
   - أمثلة ظاهرة: `YACV hero landmark tabs block keyboard navigation`, `Editable brochure fixed width breaks reflow and landmarks`, `Editable brochure coral text fails WCAG contrast minimum` *(ملاحظة: يبدو أنها اقتراحات من قالب سابق/غير مرتبط بعد بالكود الفعلي لـ `BSS_Odoo19_Malang_Edition`!).*
   - كل اقتراح يوفّر زر **`>_ Run via CLI`**.
2. **`Optimize System Performance`**
   - Status: `Not running` (`Not enough context to run this loop` — ينتظر ربط مستودع GitHub).

## 3. خطوات الربط النظيفة (بعد عرض الدكتور غداً)
1. نفّذ التذكرة **`T-01`** في `docs/blueprint/03_CHEAP_AGENT_EXECUTION_BACKLOG.md`:
   - ثبّت `Git`: `winget install --id Git.Git -e --source winget`
   - هيّئ المستودع داخل `BSS_Odoo19_Malang_Edition` (تأكد أن `.env.local` خارج التتبع في `.gitignore`)، وادفع إلى مستودع GitHub.
2. من لوحة Stitch Loop المفتوحة أمامك، اضغط زر **`Connect GitHub`** واختر مستودع `BSS_Odoo19_Malang_Edition` ثم راجع تبويب `Context` (تأكد من صفر أسرار).
3. *(اختياري — عبر الطرفية لتوفير الحصة)*: شغّل `npx @google/stitch` ثم `stitch enable loop`، أو اضغط `>_ Run via CLI` في أي اقتراح لنسخ أمر التنفيذ المباشر.
