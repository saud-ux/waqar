# وقار — كود أولي اختُبر محليًا لتقليل عمل Claude Code

هذه إضافة عملية للمصادر والأصول والقرارات المعتمدة؛ **ليست تطبيق Xcode مكتملًا**.

## الملفات
- `research/implementation-starter/WaqarNotificationRenderer.swift`: تحميل نصوص الإشعارات العشرة من JSON وتنفيذ المتغيرات مع البدائل الآمنة، بما فيها نص الإقامة النهائي.
- `research/implementation-starter/WaqarDailyState.swift`: العدادات اليومية مع السجل، تأكيد الختمة، تسجيل الصلاة «أُدِّيت» فقط، ونموذج حفظ موضع القراءة.
- `research/implementation-starter/MP3QuranCatalogRepository.swift`: جلب قائمة تسجيلات القراء من MP3Quran على شبكة فعلية وتخزين آخر نسخة سليمة محليًا؛ **ليس** مشغلًا صوتيًا ولا تصريح ترخيص.
- `research/implementation-starter/WaqarImplementationTests.swift`: اختبار تلقائي لقرارات المستخدم والمنطق.
- `research/implementation-starter/README.md`: أوامر التشغيل وحدود ما تم إنجازه.

## العمل التالي على Claude Code
1. شغّل الاختبارات المرفقة وافتح سجل الأخطاء إن وجد.
2. أنشئ مشروع SwiftUI + App/Widget targets، وادمج المنطق المرفق تدريجيًا.
3. جهّز اختبارات UI على iPhone للموقع والتنبيهات والأذكار والقرآن.
4. أضف طبقة صلاحيات وأدلة حقوق للمواد الصوتية؛ لا تنشر أذان إسلام ويب غير المصرّح به.
5. حمّل النص القرآني الرسمي والتفسير الميسر من مجمع الملك فهد، مع فحص الملفات والترخيص والمطابقة، قبل إصدار App Store.
6. حافظ على الصور والتصاميم النهائية والأيقونة C Light ومجموعة إشعارات وقار كما هي.

## المصادر الخارجية
- MP3Quran API: https://www.mp3quran.net/ar/api
- MP3Quran usage note: https://www.mp3quran.net/eng/contact-us
- مجمع الملك فهد: https://qurancomplex.gov.sa/quran-dev/
- Apple notification sound: https://developer.apple.com/documentation/usernotifications/unnotificationsound
- Apple location: https://developer.apple.com/documentation/corelocation/requesting-authorization-to-use-location-services
- Adhan Swift: https://github.com/batoulapps/adhan-swift
