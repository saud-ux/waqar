# إعداد وقار لـ TestFlight من Windows — خطوات المالك (المرحلة 08)

<div dir="rtl">

هذه الخطوات تُجهِّز التوقيع فقط. **لا يُبنى ولا يُرفع أي إصدار في هذه المرحلة**؛ الأرشيف الموقَّع في المرحلة 09، والرفع
الأول إلى TestFlight في المرحلة 10 وبموافقة منفصلة منك.

التفاصيل التقنية والأوامر الكاملة بالإنجليزية في [APPLE_SIGNING_AND_SECRETS.md](APPLE_SIGNING_AND_SECRETS.md).

**تحديث المالك (2026-10-27) — أفاد به المالك ولم يُتحقَّق منه بشكل مستقل:**

- الخطوات ٣ إلى ٧ تمّت: معرّف التطبيق موجود، وسُجِّل معرّف الودجت والـ App Group، وفُعِّلت App Groups على المعرّفين،
  وأُضيف السر ‎`ASC_PRIVATE_KEY`‎.
- توجد شهادتا Apple Distribution تنتهيان في 2027، لكن المفتاح الخاص المطابق لم يُسترجَع بعد.
- المتبقي: الخطوات ٨ إلى ١٢ (المفتاح و‎`.p12`‎، ملفّا التوزيع، أسرار التوقيع، الفحص).

**تحديث لاحق (2026-10-27) — اكتملت خطوات المالك:**

- استُخدمت شهادة موجودة تنتهي في 2027-10-04 بعد إثبات تطابق مفتاحها، وأُنشئ ملف ‎`.p12`‎.
- ملفّا التوزيع ‎`WAQAR App Store`‎ و‎`WAQAR Widgets App Store`‎ نجحا في الفحص (‎`RESULT: OK`‎) بالشهادة نفسها.
- الأسرار السبعة موجودة في GitHub.
- قرارا المالك: التشفير معفى، والخصوصية «لا تُجمع أي بيانات».
- المتبقي: فحص macOS بعد تجدد حصة Actions، ثم الأرشيف الموقّع في المرحلة 09 بموافقة منفصلة.

## قبل أن تبدأ: قواعد الأمان

- لا تُرسل في المحادثة أو في أي ملف داخل المشروع: كلمة مرور Apple ID، رموز التحقق، محتوى ملف ‎`.p8`‎، كلمة مرور ‎`.p12`‎،
  أو أي مفتاح خاص.
- احفظ ملفات التوقيع في مجلد خاص **خارج المشروع وخارج Dropbox**، مثل ‎`C:\Users\ASUS\WaqarSigning\`‎. مجلد المشروع
  نفسه داخل Dropbox، وأي ملف بجانبه تتم مزامنته.
- لا تحذف ولا تلغي (Revoke) أي مفتاح أو شهادة موجودة، ولا تُنشئ تطبيقًا جديدًا في App Store Connect؛ تطبيق «وقار»
  موجود بالفعل.
- إذا ظهر في صفحات Apple خيار لا يطابق هذا الدليل، توقّف واسألني قبل المتابعة.

## المعرّفات المعتمدة (لا تغيّرها)

| العنصر | القيمة |
|---|---|
| Team ID | ‎`N2KXQ7MVY3`‎ |
| التطبيق | ‎`com.saudux.waqar`‎ |
| الودجت | ‎`com.saudux.waqar.widgets`‎ |
| App Group | ‎`group.com.saudux.waqar`‎ |
| التطبيق في App Store Connect | وقار · iOS · العربية · SKU ‏‎`WAQAR-IOS-001`‎ |

## الخطوات

### ١. جهّز المجلد الخاص ومدير كلمات المرور

أنشئ ‎`C:\Users\ASUS\WaqarSigning\`‎، وجهّز مدير كلمات مرور لحفظ كلمة مرور ‎`.p12`‎ ونسخة احتياطية من الملفات.

### ٢. تأكّد من العضوية والـ Team ID

افتح حسابك في Apple Developer وتأكّد أن العضوية فعّالة وأن رقم الفريق هو ‎`N2KXQ7MVY3`‎.

هذا الرقم ليس سرًّا، وهو مطابق للمتغيّر ‎`APPLE_TEAM_ID`‎ في GitHub (تم التحقق منه في 2026-10-27).

### ٣. تأكّد من وجود معرّف التطبيق

افتح [قائمة المعرّفات](https://developer.apple.com/account/resources/identifiers/list) وتأكّد من وجود
‎`com.saudux.waqar`‎. لا تُنشئه مرة أخرى.

### ٤. سجّل معرّف الودجت

سجّل App ID صريحًا (Explicit) باسم ‎`com.saudux.waqar.widgets`‎، باتباع
[Register an App ID](https://developer.apple.com/help/account/identifiers/register-an-app-id/).

لا تفعّل **Push Notifications**؛ وقار يستخدم إشعارات محلية فقط.

### ٥. سجّل الـ App Group

سجّل المجموعة ‎`group.com.saudux.waqar`‎ باتباع
[Register an app group](https://developer.apple.com/help/account/identifiers/register-an-app-group/).

### ٦. فعّل App Groups على المعرّفين

على ‎`com.saudux.waqar`‎ **و** ‎`com.saudux.waqar.widgets`‎:

- فعّل قدرة App Groups، واختر ‎`group.com.saudux.waqar`‎ لكل منهما
  ([Enable app capabilities](https://developer.apple.com/help/account/identifiers/enable-app-capabilities/)).
- لا تفعّل أي قدرة أخرى.

### ٧. مفتاح App Store Connect ‏(‎`.p8`‎)

- المفتاح ‎`Waqar-TestFlight`‎ موجود، والسرّان ‎`ASC_KEY_ID`‎ و‎`ASC_ISSUER_ID`‎ مضافان.
- Apple تسمح بتنزيل ملف ‎`.p8`‎ **مرة واحدة فقط**
  ([Creating API keys](https://developer.apple.com/documentation/appstoreconnectapi/creating-api-keys-for-app-store-connect-api)).

**إذا كان الملف لديك:**
1. انقله إلى المجلد الخاص.
2. انسخ نصّه إلى الحافظة دون عرضه (PowerShell):

```powershell
Get-Content -Raw "$HOME\WaqarSigning\AuthKey_XXXXXXXXXX.p8" | Set-Clipboard
```

3. في GitHub افتح **Settings → Secrets and variables → Actions**، وأضف سرًّا في المستودع باسم ‎`ASC_PRIVATE_KEY`‎، ثم
   الصق النص كاملًا مع سطري BEGIN وEND.
4. امسح الحافظة:

```powershell
Set-Clipboard -Value " "
```

**إذا فُقد الملف:** لا تُنشئ مفتاحًا جديدًا ولا تلغِ القديم الآن. أخبرني فقط، وسنقرّر معًا؛ استبدال ‎`ASC_KEY_ID`‎
يحتاج موافقتك.

### ٨. طلب الشهادة (CSR) وشهادة Apple Distribution

**ابدأ بمحاولة استخدام شهادة موجودة:** اتّبع القسم 6a في الدليل الإنجليزي للبحث عن المفتاح الخاص لإحدى الشهادتين
الحاليتين وإثبات تطابقه. هذه الطريقة لا تغيّر شيئًا في حساب Apple. إذا لم يُعثر على مفتاح مطابق، فنفّذ الخطوات التالية
لإنشاء مفتاح وشهادة جديدين، ولا تلغِ أي شهادة قبل أن نتشاور.

1. افتح **Git Bash** ونفّذ الأمرين من القسم 6 في الدليل الإنجليزي. يُنتجان ملف ‎`waqar_distribution.key`‎ (المفتاح
   الخاص، لا يغادر جهازك) وملف ‎`waqar_distribution.certSigningRequest`‎.
   - Apple توثّق إنشاء الطلب عبر Keychain Access على Mac
     ([Create a certificate signing request](https://developer.apple.com/help/account/certificates/create-a-certificate-signing-request/)).
   - طريقة OpenSSL بديل غير موثّق من Apple لكنه شائع، والاختيار لك.
2. أنشئ شهادة من نوع **Apple Distribution** بالملف ‎`.certSigningRequest`‎
   ([Create a certificate](https://developer.apple.com/help/account/certificates/create-a-certificate))، ونزّل
   ملف ‎`.cer`‎ إلى المجلد الخاص.
3. إذا ظهر أن الحد الأقصى للشهادات قد بلغ، **لا تلغِ شهادة** قبل أن نتشاور.

### ٩. أنشئ ملف ‎`.p12`‎

1. نفّذ أوامر القسم 6 في الدليل الإنجليزي. تستخدم خوارزميات متوافقة مع macOS، لأن OpenSSL 3 يستخدم افتراضيًا تشفيرًا
   قد يرفضه جهاز البناء.
2. اختر كلمة مرور طويلة عشوائية واحفظها في مدير كلمات المرور.
3. احفظ نسخة احتياطية من ‎`.p12`‎ وكلمة مروره والمفتاح ‎`.key`‎ في مكان مشفّر، ثم احذف نسخ ‎`.key`‎ و‎`.pem`‎ المكشوفة
   من المجلد.

### ١٠. أنشئ ملفَّي التوزيع (Provisioning Profiles)

بعد الخطوة ٦ وليس قبلها، أنشئ ملفين من نوع **App Store** بشهادة Apple Distribution
([Create an App Store provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)):

| الاسم المقترح | المعرّف |
|---|---|
| ‎`WAQAR App Store`‎ | ‎`com.saudux.waqar`‎ |
| ‎`WAQAR Widgets App Store`‎ | ‎`com.saudux.waqar.widgets`‎ |

نزّلهما إلى المجلد الخاص، ثم افحصهما محليًا (لا يُرسل الفحص شيئًا):

```bash
python -X utf8 scripts/inspect_provisioning_profile.py app    ~/WaqarSigning/WAQAR_App_Store.mobileprovision
python -X utf8 scripts/inspect_provisioning_profile.py widget ~/WaqarSigning/WAQAR_Widgets_App_Store.mobileprovision
```

يجب أن تظهر النتيجة ‎`RESULT: OK`‎، وأن تطابق بصمة الشهادة (SHA-1) بصمة ‎`.p12`‎.

### ١١. أضف أسرار التوقيع في بيئة ‎`testflight`‎

في GitHub افتح **Settings → Environments → testflight**، وأضف هذه الأسرار الأربعة بالأسماء نفسها تمامًا:

| السر | المحتوى |
|---|---|
| ‎`APPLE_DISTRIBUTION_P12_BASE64`‎ | ‎`.p12`‎ بصيغة base64 |
| ‎`APPLE_DISTRIBUTION_P12_PASSWORD`‎ | كلمة مرور ‎`.p12`‎ |
| ‎`APP_PROVISIONING_PROFILE_BASE64`‎ | ملف التطبيق بصيغة base64 |
| ‎`WIDGET_PROVISIONING_PROFILE_BASE64`‎ | ملف الودجت بصيغة base64 |

لنسخ base64 دون عرضه (PowerShell)، بدّل اسم الملف لكل سر:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\WaqarSigning\waqar_distribution.p12")) | Set-Clipboard
```

امسح الحافظة بعد كل لصق.

اختياريًا، أضف المتغيّرين ‎`WAQAR_WIDGET_BUNDLE_ID`‎ = ‎`com.saudux.waqar.widgets`‎ و‎`WAQAR_APP_GROUP_ID`‎ =
‎`group.com.saudux.waqar`‎ في **Variables** (هذه ليست أسرارًا). لا تضع أي مفتاح أو كلمة مرور في Variables.

### ١٢. تحقّق وأبلغني

نفّذ من مجلد المشروع:

```bash
python -X utf8 scripts/check_release_config.py --github
```

يقرأ الفحص **أسماء** الأسرار فقط ولا يطبع أي قيمة. إذا ظهر سطر ‎`could not read`‎ أو خطأ SSL فهي مشكلة اتصال مؤقتة؛
أعد التشغيل. أرسل لي النتيجة (سطور PASS/PENDING/FAIL)، ثم أخبرني بأمرين:
- هل سُجّل الودجت والمجموعة؟
- هل نجح فحص الملفين؟

في App Store Connect ([التطبيقات](https://appstoreconnect.apple.com/apps)) تأكّد فقط من وجود «وقار». لا تُنشئ مجموعة
مختبرين ولا ترفع شيئًا الآن، فهذا للمرحلة 10.

## ما بعد هذه المرحلة (ليس الآن)

| المرحلة | ما يحدث | يحتاج |
|---|---|---|
| 09 | أرشيف موقَّع وIPA في GitHub Actions، يدويًا من ‎`main`‎ فقط | اكتمال الخطوات أعلاه، وعودة دقائق Actions المجانية، ودمج المراحل 06–08 |
| 10 | أول رفع إلى TestFlight للمختبرين الداخليين | موافقتك المنفصلة، وجواب سؤال التشفير (Export Compliance) |

**سؤال التشفير:** وقار لا يستخدم إلا التشفير المدمج في iOS (اتصالات HTTPS عبر Apple). التوصية الإجابة بأنه لا يستخدم
تشفيرًا غير معفى، لكن القرار لك. التفاصيل في [APP_PRIVACY_ASSESSMENT.md](content/APP_PRIVACY_ASSESSMENT.md)، ودليل
Apple:
[Export compliance documentation](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption).

</div>
