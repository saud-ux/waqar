# وقار — المرحلة 6: مشغل التلاوات والتنزيل

هذه حزمة **بنية تشغيل حقيقية قابلة للاختبار** وليست تطبيقًا كاملًا ولا تحمل أي تسجيلات صوتية.

## الوضع الفعلي
- `WaqarAudioPlaybackCore`: مخطط المسارات/التراخيص ومنطق بث/تنزيل آمن مع مخزن صوتيات محلي.
- `iOS/WaqarAVPlayerAdapter.swift`: محول AVPlayer يبدأ التشغيل ويتحكم بالإيقاف والاستئناف والسرعة (يلزمه اختبار Xcode).
- `VerifiedAudioGrant`: **مانع نشر افتراضي**. بدون مراجعة موثقة للصوت المحدد، يُرفض البث والتنزيل.
- `URLSessionAudioDownloading`: تنزيل في المقدمة فقط (لا توجد مزاعم باستمرار التنزيل عند إغلاق التطبيق).
- لا تُفترض معرّفات عمر بن ضياء أو روابط MP3، ولا توجد تسجيلات مضمّنة.
- `data/RECORDING_RIGHTS_APPROVAL_TEMPLATE.json` مثال غير معتمد **وليس ترخيصًا**.

## الاختبار
`cd progressive/phase-06 && swift test`

## الدمج في iPhone
1. أضف الحزمة إلى مشروع Xcode، وملف iOS/ إلى هدف التطبيق.
2. استخدم `WaqarReciterResolver` من المرحلة الثالثة لإنشاء قائمة التسجيلات التي يعلن المصدر توفرها.
3. استخرج عنوان **المسار الصريح المتحقق منه**؛ لا تركّب العنوان من `server` بالتخمين.
4. تحقق من الإذن للتسجيل والوظيفة المطلوبة (.streaming / .offlineDownload).
5. استدعِ `WaqarAVPlayerAdapter.stream(track:grant:)` ليتحقق من إذن البث بنفسه، أو استدعِ `WaqarOfflineAudioLibrary.download` للتنزيل.
6. يمكن تشغيل ملف محلي بعد اجتياز الحقوق والتحقق من وجوده عبر `playDownloaded(track:grant:fileURL:)`، دون استخدام الشبكة. خذ عنوان الملف من `localPlaybackURL` حصراً.
7. أضف خيار حذف التنزيلات، وإظهار المساحة الفعلية، وأخطاء اتصال واضحة.
8. للتحميل الحقيقي أثناء تعليق التطبيق: `URLSessionConfiguration.background` + delegate وإعادة الاتصال بالجلسة على iOS؛ غير منفذ بهذه الحزمة.
9. للتشغيل في الخلفية: فعّل Background Modes > Audio في Xcode. جرّب الاتصال والمقاطعات والسماعات على iPhone فعلي.
10. أذان ناصر القطامي وياسر الدوسري **منفصلان** عن تلاوات القرآن، ومحتواهما يحتاج تصريحًا صريحًا ومصدرًا موثقًا. لا تستخدم ملفات الأذان الكامل كصوت إشعار محلي طويل.

## حدود التحقق
الاختبارات تعمل على Swift/Linux ولا تثبت عمل واجهات AVFoundation أو الحقوق الشرعية/التجارية أو وجود ملفات MP3 في الوقت الحقيقي.

مراجع: https://www.mp3quran.net/ar/api ; https://www.mp3quran.net/eng/contact-us ; https://developer.apple.com/documentation/foundation/downloading-files-in-the-background ; https://developer.apple.com/documentation/avfoundation/configuring-your-app-for-media-playback

## قيود متعمدة
- مشغل AVPlayer الخاص بـiOS لم يُبنَ في بيئة Xcode ولم يخضع لاختبار جهاز فعلي.
- تنزيل الملفات **أثناء استخدام التطبيق فقط**؛ الاستئناف في الخلفية عند تعليق التطبيق يحتاج `URLSessionConfiguration.background` و`URLSessionDownloadDelegate`، وليس مشمولًا.
- التحقق من ترويسة ID3 ليس بديلاً عن فحص فك ترميز الملف صوتيًا على الجهاز.
- السماح فقط بمضيفات `mp3quran.net` حاليًا؛ أي مصادر لاحقة تتطلب مراجعة نطاقات وحقوق إضافية.
- تسجيلات الأذان ليست جزءًا من هذه المكتبة ولا يجوز نسبتها إلى مؤذّن محدد دون إثبات المصدر والترخيص.
