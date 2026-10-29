# وقار — خطة نشر صفحة سياسة الخصوصية مجانًا

> **✅ منشورة ومتحقَّق منها (2026-10-27):** `https://saud-ux.github.io/waqar-privacy/`
> - المستودع `saud-ux/waqar-privacy` (عام، commit `5b4005a`)، أنشأه Claude بطلب المالك الصريح.
> - الصفحة الحيّة مطابقة حرفيًا لـ`site/index.html`.
> - مستودع `saud-ux/waqar` ما زال خاصًا.
> - **صفحة الدعم** (2026-10-27، بموافقة المالك): `https://saud-ux.github.io/waqar-privacy/support.html`، من [SUPPORT_AR.md](SUPPORT_AR.md)، بنفس التصميم. يربط تذييل كل صفحة بالأخرى.
> - ما يلي في هذا الملف سجلّ للخطة كما أُعدّت.

**الحالة (قبل النشر):**
- الصفحة مُعَدّة محليًا: [`site/index.html`](site/index.html)، مع [`site/README.md`](site/README.md).
- تُولَّد آليًا من [PRIVACY_POLICY_AR.md](PRIVACY_POLICY_AR.md)، فالنصّان متطابقان دائمًا.
- **التصميم بثيم التطبيق** (طلب المالك 2026-10-27):
  - الأيقونة المعتمدة C Light بلا تعديل؛
  - بانر الأفق والمسجد مرسوم كما في `WaqarHeaderBanner`؛
  - بطاقات كريمية بزوايا 20؛
  - بطاقة الخلاصة الخضراء الداكنة، وصفوف البيانات وشارات «على جهازك» بنمط صفوف التطبيق؛
  - الوضع الفاتح فقط مثل التطبيق، وأرقام عربية في الفهرس؛
  - كل الرسومات SVG داخل الصفحة، فلا تُحمَّل أي صورة أو ملف خارجي.
- **لم يُنشر شيء، ولم يُنشأ أي مستودع، ولا يوجد رابط حيّ.**
- مستودع `saud-ux/waqar` يبقى **خاصًا** ولا يُمسّ.

## 1. الطريقة: GitHub Pages من مستودع عام منفصل `waqar-privacy`

| البند | التفاصيل |
|---|---|
| التكلفة | مجاني: Pages متاح للمستودعات العامة في الخطة المجانية |
| المحتوى | `index.html` و`README.md` فقط، دون أي كود من وقار |
| الأمان | لا نصوص برمجية ولا ملفات تعريف ارتباط ولا تحليلات ولا خطوط خارجية، مع سياسة أمان محتوى صارمة (`default-src 'none'`) |
| HTTPS | تلقائي (Enforce HTTPS) |
| دقائق Actions | النشر من فرع قد يُظهر تشغيلًا باسم «pages build and deployment» في المستودع **العام**. لا يُخصم من رصيد المستودع الخاص (**OWNER CHECK** في صفحة Usage) |

**الرابط المتوقّع (ليس حيًّا):** `https://saud-ux.github.io/waqar-privacy/`. يُعتمد فقط بعد فتحه والتحقق منه.

## 2. قبل النشر (إلزامي)

1. ✅ القيم: الاسم `Saud Alhmad` والبريد `waqar.support.sa@gmail.com` (أكّدهما المالك ومُدرجان). تاريخ السريان = **يوم النشر الفعلي** (قرار المالك).
2. **أنا (يوم النشر، محليًا):**
   ```bash
   python -X utf8 docs/app-store/privacy/tools/build_privacy_page.py --effective-date "<تاريخ يوم النشر>"
   ```
   ثم:
   ```bash
   python -X utf8 docs/app-store/privacy/tools/build_privacy_page.py --require-final
   ```
   يجب أن تكون النتيجة: `RESULT: valid and final`.
3. أرسل لك الصفحة النهائية لتراجعها على iPhone.
4. **أنت:** موافقة صريحة على النشر، واختيار الخيار أ أو ب أدناه.

## 3. النشر

### الخيار أ (موصى به، لأنك على iPhone): أنفّذه أنا بعد موافقتك

1. أنشئ مستودعًا **عامًّا** `saud-ux/waqar-privacy` عبر GitHub API، وأرفع إليه `index.html` و`README.md` فقط.
2. أفعّل Pages: الفرع `main`، المجلد `/ (root)`، مع HTTPS.
3. أتحقق بعد التفعيل:
   - استجابة 200 عبر HTTPS؛
   - عنوان الصفحة؛
   - لا `[[`؛
   - لا نصوص برمجية.
4. أرسل لك الرابط **الفعلي المتحقَّق منه** فقط.

### الخيار ب: تنفّذه أنت من iPhone (خطوة بخطوة)

| # | افعل |
|---|---|
| 1 | احفظ ملف `index.html` النهائي الذي أرسله لك في تطبيق «الملفات» |
| 2 | Safari ← `https://github.com/new` ← Repository name: `waqar-privacy` ← **Public** ← فعّل **Add a README file** ← **Create repository** |
| 3 | **Add file** ← **Upload files** ← اختر `index.html` ← **Commit changes** |
| 4 | **Settings** ← **Pages** ← Source: **Deploy from a branch** ← Branch: `main` و`/ (root)` ← **Save** |
| 5 | انتظر دقائق حتى يظهر «Your site is live at …»، ثم فعّل **Enforce HTTPS** |
| 6 | افتح الرابط وأرسله لي لأتحقق منه |

## 4. بعد التحقق من الرابط

1. App Store Connect ← App Privacy ← Privacy Policy ← **Edit** ← الرابط ← **Save**. راجع [APP_STORE_PRIVACY_ANSWERS_AR.md](APP_STORE_PRIVACY_ANSWERS_AR.md)، المرحلة ب.
2. **رابط داخل التطبيق:**
   ```bash
   python -X utf8 docs/app-store/privacy/tools/prepare_privacy_link_patch.py <الرابط>
   ```
   يُنتج الرقعة النهائية. ثم، بموافقتك، تُطبَّق على `phase-08` ويُتحقق منها في CI بعد تجدد الرصيد.
3. أي تحديث لاحق: عدّل `PRIVACY_POLICY_AR.md` ← أعد البناء ← استبدل `index.html` في `waqar-privacy`. الرابط لا يتغيّر.

## 5. بدائل (غير موصى بها)

| البديل | السبب |
|---|---|
| Cloudflare Pages / Netlify | حساب وخدمة إضافيان دون حاجة |
| Pages من المستودع الخاص | يتطلب خطة مدفوعة وقد يكشف محتوى. **مرفوض** |
| جعل `saud-ux/waqar` عامًّا | **ممنوع** |
