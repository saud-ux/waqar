# ✅ تحديث المرحلة الثامنة (26 أكتوبر 2026)

أُضيف الآن **مصدر مشروع SwiftUI + XcodeGen** وشاشات وقار الخمس والـ10 Widgets. لم يُبن المشروع على Mac؛ راجع `22_PHASE_08_SWIFTUI_WIDGETS_AR.md` وتعليمات `progressive/phase-08/WaqarXcodeStarter/README_AR.md`. يجب استكمال اعتماد محتوى القرآن والأذكار وحقوق الصوت قبل النشر.

---

**تحديث المرحلة السابعة (26 أكتوبر 2026):** اجتازت مكتبة جدولة الصلاة والموقع والإشعارات **37 اختبار Swift محليًا**، مع فحوصات سلامة الهوية 36/36. افتح `21_PHASE_07_PRAYER_LOCATION_NOTIFICATIONS_AR.md` ثم `progressive/phase-07/CLAUDE_HANDOFF_EN.md` وشغل `bash progressive/run_phase_07_checks.sh`. **لم تُختبر بعد حسابات Adhan Swift الفعلية ولا صلاحيات iOS وتنبيهات الجهاز**؛ يلزم Xcode والتحقق من مواقيت المدن.

---

**جديد — المرحلة السادسة:** حزمة Swift لاختبار تشغيل/تنزيل الصوت المحلي. شغّل `bash progressive/run_phase_06_checks.sh` واقرأ `20_PHASE_06_AUDIO_PLAYBACK_AR.md`، ثم `progressive/phase-06/CLAUDE_HANDOFF_EN.md`. **لا صوتيات مرخّصة مضمنة؛ اختبار Xcode والجهاز لم يكتمل.**

**جديد — المرحلة الخامسة:** راجع `18_PHASE_05_OFFLINE_QURAN_AR.md`، واختبر بـ `bash progressive/run_phase_05_checks.sh`، وتعليمات Claude في `progressive/phase-05/CLAUDE_HANDOFF_EN.md`. **بيانات الآيات الكاملة غير مضمنة حتى الحصول على الملف الرسمي والتحقق منه**.

## المرحلة الرابعة — بيانات أذكار مرشحة + بنية Swift + فحص قبل النشر

اقرأ `progressive/PHASE_04_SUMMARY_AR.md` وشغّل `bash progressive/run_phase_04_checks.sh`. **لم تُعتمد النصوص شرعيًا للنشر بعد**؛ ملف الإنتاج فارغ عمدًا.

---

# جديد: المرحلة الثالثة مكتملة باختبارات حقيقية

**ابدأ من `progressive/00_START_AR.md`**. جميع المراحل 01–03 مكتملة منطقيًا، والمرحلة التالية هي 04 (بيانات الأذكار). لتكرار الاختبارات شغّل `bash progressive/run_phase_03_checks.sh`. بيانات API الحية وحقوق الصوت لم تُحسم بعد؛ ليست هذه نسخة iPhone مبنية.

---

# جديد: وضع التنفيذ المتدرج

بدل بناء التطبيق دفعة واحدة: افتح `progressive/00_START_AR.md`. **المراحل 1 و2 و3 مكتملة باختبارات حقيقية**، وكود الحفظ المحلي جاهز كـSwift Package في `progressive/phase-02/`. المهمة التالية محددة في `progressive/CLAUDE_CODE_PHASE_04.txt`. للتحقق: `bash progressive/run_phase_03_checks.sh`.

---

# وقار — النسخة النهائية لحزمة Claude Code (تصميم معتمد)

**وقار | WAQAR** تطبيق إسلامي عربي أصلي لأجهزة Apple، مع أولوية iPhone + Widgets.

## تحديث القرارات النهائية — 26 أكتوبر 2026
اقرأ أولًا `13_OWNER_APPROVED_DECISIONS_AR.md` و`14_APPROVED_NOTIFICATIONS_AR.md` و`15_IMPLEMENTATION_UPDATE_EN.md` وملفي JSON في مجلد `config/`. هذه **تعليمات مالك التطبيق النهائية** وتنسخ أي صياغة قديمة متعارضة. التفاصيل تشمل القراء الخمسة، مؤذني الأذان، تصفير الأذكار يوميًا، تأكيد الختمة، الموقع أثناء السفر، الرئيسية فور الإطلاق، الإشعارات العشرة حرفيًا. جميع المراجع البصرية السابقة محفوظة.

## أهم شيء
- تم اعتماد **أيقونة C LIGHT** في `branding/Waqar_C_Light_APPROVED_1024.png`، ومرفق مصدر SVG قابل للتعديل.
- ملف الأيقونة الجاهز لـXcode: `ready-for-xcode/Assets.xcassets/AppIcon.appiconset/`.
- توزيع الرئيسية من **صورة المستخدم الثانية**، وألوان الواجهة من **صورة المستخدم الأولى**.
- **لا تعيد تصميم الواجهات المعتمدة ولا تنسخ النصوص الشرعية والأوقات من الصور.**

## جميع الصور داخل الملف
- افتح `00_OPEN_FIRST_VISUAL_GUIDE.md` لرؤية صور الواجهات بأسماء الملفات والشرح؛ الصور مضمنة داخل نفس الحزمة.
- افتح `OPEN_VISUAL_GALLERY.html` بعد فك الضغط لمعرض صور يعمل بدون إنترنت.
- الأيقونة C Light موجودة داخل الحزمة أيضًا بصيغتي PNG وSVG وداخل `AppIcon.appiconset`.

## بداية Claude Code
1. فك ضغط الحزمة داخل مجلد المشروع على Mac.
2. افتح Terminal في المجلد ثم `claude`.
3. الصق محتوى `07_PASTE_IN_CLAUDE_CODE.txt` في محادثة Claude Code.
4. سيقرأ Claude بقية ملفات الحزمة، ثم ينشئ مشروع SwiftUI تدريجيًا ويختبره حيث تتوفر بيئة Xcode.

## أهم الملفات
- `00_OPEN_FIRST_VISUAL_GUIDE.md` — الصور المرجعية مرتبة ومضمّنة عبر روابط محلية.
- `OPEN_VISUAL_GALLERY.html` — معرض صور يمكن فتحه في المتصفح دون إنترنت.
- `07_PASTE_IN_CLAUDE_CODE.txt` — رسالة البدء.
- `13_OWNER_APPROVED_DECISIONS_AR.md` و`14_APPROVED_NOTIFICATIONS_AR.md` و`15_IMPLEMENTATION_UPDATE_EN.md` — أحدث القرارات الملزمة.
- `config/WAQAR_APPROVED_DECISIONS.json` و`config/WAQAR_NOTIFICATION_COPY_AR.json` — قواعد منظمة قابلة للقراءة البرمجية.
- `02_CLAUDE_CODE_MASTER_PROMPT_EN.md` — عقد التنفيذ الشامل.
- `01_PRODUCT_SPEC_AR.md` — المتطلبات كاملة بالعربية.
- `10_VISUAL_BUILD_MAP_AR.md` — ترتيب مراجع الصور المعتمدة والخريطة التفصيلية للشاشات.
- `11_ASSETS_USAGE_EN.md` — تعليمات دمج صور الأيقونة والمرجع مع Xcode.
- `05_DESIGN_TOKENS.json` — ألوان وأنماط قابلة للاستخدام برمجيًا.
- `references/` — الصور الأصلية المختارة من المستخدم والمراجع المعتمدة.
- `ui-references/` — صور منفصلة للشاشات والأقسام والـWidgets.
- `branding/` — شعار C Light النهائي.
- `ready-for-xcode/` — أيقونة iOS الجاهزة بصيغة Asset Catalog.
- `WAQAR_VISUAL_REFERENCE_SHEET.jpg` — معاينة سريعة للصور.
- `03_SOURCE_AND_RIGHTS.md` و`04_QA_RELEASE_CHECKLIST.md` و`12_DELIVERY_VERIFICATION.md` — تراخيص واختبارات.

## حقائق التسليم
- الحزمة **مواصفات وأصول مرجعية وتعليمات تنفيذ**. ليست تطبيق Xcode مبنيًا أو مختبرًا.
- كل الأوقات والتواريخ والبيانات على صور المعاينة أمثلة غير حية.
- اسم «وقار» اختاره صاحب المشروع؛ فحص العلامة التجارية والحقوق لا يزال مطلوبًا قبل النشر.
- يستخدم Xcode ملف PNG مربّع 1024×1024 ويطبّق النظام زواياه المستديرة؛ لهذا الأيقونة المصدر غير مدوّرة.


## إضافات البحث 26 أكتوبر 2026
قائمة مصادر موثقة للتلاوة والأذان والمصحف والمواقيت في `research/WAQAR_RESEARCH_SOURCES_AR.md`. هذه نتائج بحث وروابط، وليست ملفات صوتية أو تراخيص مكتسبة تلقائيًا. اقرأ `research/CLAUDE_CODE_SOURCE_INTEGRATION_EN.md` قبل تنفيذ الصوت.

## تسليم مصادر جاهزة لـClaude Code
افتح `research/WAQAR_SOURCE_READINESS_MATRIX_AR.md` لمصفوفة المصادر والموانع. في `research/starter-code/` نموذج Swift قابل للاختبار (بيانات تجريبية وليست تسجيلات)، و`research/tools/waqar_preflight.py` للتحقق من الثوابت وسلامة التسليم. اقرأ `research/APPLE_LOCATION_AND_AUDIO_GATES_EN.md` قبل طلب صلاحيات الموقع وتشغيل أصوات الإشعارات.

## إضافة عملية: Swift starter (26 أكتوبر 2026)
انظر `16_COMPILED_SWIFT_STARTER_AR.md` و`research/implementation-starter/README.md`. تحتوي على كود بيانات وإشعارات وحفظ تقدم، واختبارات محلية؛ **لا توجد واجهات Xcode أو أصوات مرخّصة مضمنة**.

## الملفات التنفيذية الجديدة
راجع `17_ENGINEERING_HANDOFF_AND_GATES_AR.md` ثم شغّل `research/implementation-starter/run_swift_checks.sh`. هذه مرحلة كود منطق واختبارات؛ وليست تطبيق iOS كامل.


## المرحلة الثالثة — إضافات جديدة
- ملفات Swift واختبارات فهرس القراء في `progressive/phase-03/`.
- تشغيل اختبار المراحل 1–3: `bash progressive/run_phase_03_checks.sh`.
- لتوجيه Claude Code بعد هذه المرحلة، افتح `progressive/CLAUDE_CODE_PHASE_04.txt`.
- وثائق API موثوقة لكن لم ينجح جلب JSON مباشر من بيئة التحضير؛ لا تدّعي توافر الصوت أو اكتمال الترخيص.


## Phase 06 — audio streaming/download engine
See `20_PHASE_06_AUDIO_PLAYBACK_AR.md` and `progressive/phase-06/README_AR.md`. Run `cd progressive/phase-06 && swift test`. Previous phases and visual assets preserved. No bundled audio or claim of live rights clearance.
