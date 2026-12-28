# فهرس نظام التصميم والهوية البصرية — من الذرّة إلى المنظومة (`Bank Syariah Simulator`)

> **الغرض:** مرجع معياري متدرّج يشرح فلسفة وهوية **`Bank Syariah Simulator` (`محاكي البنك الإسلامي`)** من أصغر عنصر (البكسل والشبكة واللون والخط) إلى أكبر منظومة (شاشات `Odoo-Institutional`، عقود `PDF` القانونية، التطبيقات الـ 12+، والميديا).
> **القاعدة التراكمية:** كل بحث عميق أو مستودع جديد يُضاف لاحقاً يُدمج «حبة حبة» في الملف المختص به داخل هذا المجلد دون هدم الأصول المعتمدة.

---

## خريطة الملفات داخل `docs/design/`

| الملف | المستوى | المحتوى |
| :--- | :--- | :--- |
| **`00_DESIGN_SYSTEM_INDEX_AND_RESOURCES.md`** | الفهرس والموارد | خريطة المجلد + **الروابط العشرة المرجعية** التي اختارها عمر. |
| **[01_BRAND_PHILOSOPHY_AND_ATOMS.md](./01_BRAND_PHILOSOPHY_AND_ATOMS.md)** | الذرّات والفلسفة (`Atoms`) | الجوهر المؤسسي، شبكة `48×48`، خندق `WCAG 1.4.11`، ألوان `Direction A`، خطوط `System 3`، الزخرفة الإسلامية الأمنية (`2–3%`)، وخط إنتاج ملفات `SVG`. |
| **[02_ODOO_INSTITUTIONAL_UX_PATTERNS.md](./02_ODOO_INSTITUTIONAL_UX_PATTERNS.md)** | المكونات والشاشات (`Molecules → Workspaces`) | عمق الحجر والورق، شريط المراحل السهمي (`<<< \| <<< \| <<<`)، `Control Panel`، أزرار الإحصائيات الذكية، نموذج `63%` + عمود التدقيق `37%`، حجز البرونز، وتصدير عقود الـ `PDF`. |
| **[03_PROMPT_DEEP_RESEARCH_COMPLETE_BANK_IDENTITY_INVENTORY.md](./03_PROMPT_DEEP_RESEARCH_COMPLETE_BANK_IDENTITY_INVENTORY.md)** | بحث عميق #1 | **برومت البحث الاستقصائي:** جرد كل ما نحتاجه لبناء هوية بصرية بنكية كاملة. |
| **[04_PROMPT_DEEP_RESEARCH_LOGO_V2_ARABIC_GEOMETRY.md](./04_PROMPT_DEEP_RESEARCH_LOGO_V2_ARABIC_GEOMETRY.md)** | بحث عميق #2 | **برومت البحث الاستكشافي للشعار (`Logo V2`):** تطوير `A` و`B` + روح الخط والزخرفة العربية (بلا هلال ولا قبة). |
| **[../PROMPT_COMPLETE_BANK_BRAND_IDENTITY_AND_ODOO_UX.md](../PROMPT_COMPLETE_BANK_BRAND_IDENTITY_AND_ODOO_UX.md)** | برومت موحّد لـ Stitch | النسخة الموحّدة الجامعة للبرومت السابق لتوليد الموكأب المباشر. |

**ملفاتك الأصلية المرجعية (للقراءة فقط):** `Sources/design/` (`Banking Color System Architecture.docx`, `Institutional Banking Logo Architecture.docx`, `Institutional Banking Typography Research.docx`, `12_app_module_logos_vector_svg_sprite.svg`, `gemini-svg.svg`, `stitch_bank_syariah_brand_icons full.zip`) و`MIZAN_ODOO_UI_BLUEPRINT/`.

---

## الروابط العشرة المرجعية المحفوظة لمرحلة البصريات والواجهات

| # | الفئة | المورد | الرابط الرسمي (محفوظ حرفياً) | متى وكيف نستخدمه؟ | حالة التوفّر المحلي |
| :-: | :--- | :--- | :--- | :--- | :---: |
| **1** | ذوق بصري | `gemini-frontend-design` | https://github.com/google-gemini/demolab/tree/main/skills/gemini-frontend-design | توجيه الذوق البصري والتخطيط والتباين عند بناء شاشات الدورة 3. | مرجع خارجي |
| **2** | معيار توثيق | `DESIGN.md` Spec | https://github.com/google-labs-code/design.md/blob/main/docs/spec.md | صياغة ملف `DESIGN.md` الرسمي المعتمد لـ Stitch والوكلاء. | مرجع خارجي |
| **3** | استخراج أنظمة | `extract-design-md` | https://github.com/google-labs-code/stitch-skills/tree/main/plugins/stitch-design/skills/extract-design-md | استخراج أنظمة التصميم المرجعية من مواقع بنوك حقيقية (`DBS / Al Rajhi / BSI`) وتحويلها لملف `DESIGN.md`. | مرجع خارجي |
| **4** | تحسين Stitch | `enhance-prompt` | https://github.com/google-labs-code/stitch-skills/tree/main/plugins/stitch-utilities/skills/enhance-prompt | صقل برومتات **Google Stitch** قبل توليد الشاشات والشعارات لتفادي القوالب العشوائية. | مرجع خارجي |
| **5** | CSS/Web حديث | `modern-web-guidance` | https://github.com/GoogleChrome/modern-web-guidance | أفضل ممارسات HTML/CSS/DOM الحديثة (`clip-path`, `popover`, `container queries`, `view transitions`). | ✅ مهارة مثبّتة محلياً |
| **6** | تدقيق الوصول | `a11y-debugging` | https://github.com/ChromeDevTools/chrome-devtools-mcp/tree/main/skills/a11y-debugging | فحص التباين `WCAG` والتركيز ولوحة المفاتيح و`ARIA` عبر Chrome DevTools MCP. | ✅ مهارة مثبّتة محلياً |
| **7** | أساسيات التصميم | `web.dev/learn/design` | https://web.dev/learn/design | قواعد التجاوب، الشبكات، المقياس البصري، وتحميل الخطوط. | مرجع خارجي |
| **8** | فلسفة هوية | Google AI-Era Identity | https://design.google/library/google-ai-era-visual-identity | مبادئ المرونة البصرية وهوية المنتجات المتعددة في عصر الذكاء الاصطناعي. | مرجع خارجي |
| **9** | صور وموكأب | `Nano Banana` Guide | https://cloud.google.com/blog/products/ai-machine-learning/ultimate-prompting-guide-for-nano-banana | توليد صور البطاقات البنكية، الموكأب، والواجهات الدعائية وتجارب الشعارات البصرية. | ✅ وكيل `image-generator` |
| **10** | فيديو وموشن | `Veo 3.1` Guide | https://cloud.google.com/blog/products/ai-machine-learning/ultimate-prompting-guide-for-veo-3-1 | إنتاج مقاطع عرض قصيرة للبنك وشروحات تدريب الطلاب والمشرفين. | مرجع خارجي |
