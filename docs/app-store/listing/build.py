import json, html

F = []  # (id, title, limit, text, note)
def add(i, title, limit, text, note=""):
    F.append(dict(id=i, title=title, limit=limit, text=text.strip("\n"), note=note))

add("name", "الاسم (Name)", 30, "وقار", "نفس اسم التطبيق على الجوال.")
add("subtitle", "العنوان الفرعي (Subtitle)", 30, "مواقيت الصلاة والقرآن والأذكار")
add("promo", "النص الترويجي (Promotional Text)", 170,
    "مواقيت الصلاة والقبلة والقرآن والأذكار في تطبيق عربي هادئ. مجاني، بدون إعلانات ولا حسابات، والمصحف والمواقيت تعمل بدون إنترنت.",
    "يمكن تعديله في أي وقت بدون مراجعة جديدة.")
add("desc", "الوصف (Description)", 4000, """
وقار تطبيق عربي هادئ يجمع مواقيت الصلاة والقرآن والأذكار والقبلة في مكان واحد. مجاني بالكامل، بدون إعلانات، وبدون حسابات.

مواقيت الصلاة
• مواقيت مدينتك مع الصلاة القادمة والوقت المتبقي.
• تحديد الموقع تلقائيًا، أو اختيار مدينتك يدويًا من أكثر من ١٦٠٠ مدينة وبدون إنترنت.
• الحساب يتم على جهازك، بطريقة أم القرى في السعودية، مع خيارات أخرى لبقية الدول.
• ضبط مواعيد الإقامة بنفسك لكل صلاة.
• التاريخ الهجري بتقويم أم القرى.

التنبيهات
• كل التنبيهات اختيارية، وتبدأ بعد موافقتك.
• تنبيه الأذان بصوتين تختار بينهما، أو صوت النظام. يشغّل التنبيه مقطعًا من الأذان، لأن نظام iOS يحدّ صوت الإشعار بثلاثين ثانية.
• تنبيه قبل الأذان بالوقت الذي تحدده، وتنبيه الإقامة.
• أذكار الصباح والمساء، وورد القرآن اليومي، والثلث الأخير من الليل، ويوم الجمعة، والإفطار في رمضان.

القرآن الكريم
• المصحف كاملًا برواية حفص، ويعمل بدون إنترنت.
• تكمل من آخر موضع وصلت له، مع البحث في الآيات والعلامات المرجعية.
• الختمة: تؤكد أنت كل صفحة أنهيتها، ولا تُحسب بالتمرير وحده، ويمكنك التراجع.
• تلاوات بأصوات ياسر الدوسري وهزاع البلوشي وماهر المعيقلي وعبدالله البعيجان، للاستماع أو التنزيل.

الأذكار
• أذكار الصباح والمساء وبعد الصلاة وغيرها، من حصن المسلم.
• عدّاد لكل ذكر، ويبدأ كل يوم من جديد.

القبلة
• بوصلة تعتمد على حساس الاتجاه في جوالك، وتنبّهك إذا انخفضت دقة القراءة.

رمضان
• عدّاد الإفطار والسحور، وصلوات اليوم، وخطة الختمة، ودعاء الإفطار.

والمزيد
• تقويم هجري، وعدّاد الطواف والسعي للعمرة، والبحث عن المساجد القريبة عبر خرائط Apple.
• ويدجتس للشاشة الرئيسية وشاشة القفل: الصلاة القادمة، المواقيت، القبلة، الورد، الأذكار، آية اليوم والمزيد.
• وضع فاتح وداكن.

الخصوصية
• لا حسابات ولا تتبّع ولا إعلانات ولا أدوات تحليل. بياناتك تبقى على جوالك.
• الموقع يُستخدم لحساب المواقيت فقط، وتقدر ترفض الإذن وتختار مدينتك يدويًا.

ملاحظة: المواقيت محسوبة على جهازك وقد تختلف دقائق قليلة عن المواقيت المحلية في مدينتك. للتأكد، راجع الجهة الرسمية في بلدك.
""")
add("keywords", "الكلمات المفتاحية (Keywords)", 100,
    "مواقيت الصلاة,أذان,قرآن,القبلة,أذكار,رمضان,مصحف,تلاوة,hijri,prayer times,adhan,quran,qibla,azkar",
    "تفصل بينها فاصلة بدون مسافات.")
add("whatsnew", "ما الجديد (What's New)", 4000, """
النسخة الأولى من وقار.
""", "للنسخة الأولى فقط.")
add("review", "ملاحظات المراجعة (App Review Notes)", 4000, """
Thank you for reviewing Waqar, a free Arabic prayer-times, Quran and adhkar app.

No sign-in is needed and there are no accounts, ads, analytics or in-app purchases.

HOW TO TEST
1. On first launch, choose "Choose city manually" and pick any city (for example Riyadh). Prayer times, the Qibla screen and the widgets work from that city, offline.
2. Quran tab: the full Hafs mushaf is bundled and works offline. Recitations stream from mp3quran.net only when the user taps play.
3. Notifications are local and optional: tap the bell icon at the top of Home. The adhan notification plays a clip of the adhan (about 24 seconds, under the 30-second iOS limit).
4. Nearby mosques (More tab) uses Apple Maps search around the selected city; it does not request a second location permission.

PERMISSIONS
- Location "While Using the App": updates prayer times for the user's city. It is optional; the user can choose a city manually instead.
- Location "Always": optional and off unless the user chooses it. It is used only to notice significant location changes after travel so that prayer times and reminders follow the new city. No location is stored on a server; the app has no server.
- Notifications: local reminders for prayer, iqama and adhkar, requested only after the user opts in.
- Background audio: recitations keep playing when the screen is locked.
- Qibla compass: uses the device's compass heading, which iOS provides with the Location permission. No separate motion permission is requested.

CONTENT
- Quran text: King Fahd Glorious Quran Printing Complex (KFGQPC) Hafs text, unmodified.
- Adhkar: Hisn al-Muslim. The app is free.
- Recitations: mp3quran.net.
- The two adhan clips are original recordings by the developer and his brother.
- Sources and licences are listed in the app: More > Sources.

The app is Arabic-only (right-to-left).
""", "بالإنجليزي لأن فريق المراجعة يقرؤها.")
add("support", "رابط الدعم (Support URL)", 0, "https://saud-ux.github.io/waqar-privacy/support.html")
add("privacy", "رابط سياسة الخصوصية (Privacy Policy URL)", 0, "https://saud-ux.github.io/waqar-privacy/")
add("email", "بريد التواصل (Contact)", 0, "waqar.support.sa@gmail.com")

meta = [
 ("التصنيف الأساسي (Primary Category)", "Lifestyle"),
 ("التصنيف الثانوي (Secondary Category)", "Reference"),
 ("التصنيف العمري (Age Rating)", "4+ (أجب «لا» على كل أسئلة المحتوى)"),
 ("السعر (Price)", "Free"),
 ("لغة التطبيق الأساسية", "Arabic"),
 ("حقوق النشر (Copyright)", "© 2026 Saud Alhmad"),
 ("App Privacy", "Data Not Collected (قرارك في 2026-10-27، وراجع النقطة ٢ في ملاحظتي)"),
 ("Export Compliance", "لا يستخدم تشفيرًا غير معفى (مضبوط في التطبيق)"),
]

for f in F:
    f["len"] = len(f["text"])
    if f["limit"] and f["len"] > f["limit"]:
        raise SystemExit(f"OVER LIMIT {f['id']}: {f['len']} > {f['limit']}")
json.dump(dict(fields=F, meta=meta), open("listing.json","w"), ensure_ascii=False, indent=1)

md = ["# نصوص متجر وقار (App Store) — ٢٤ نوفمبر ٢٠٢٦", "",
      "المصدر لصفحة النسخ. يولّده `build.py`. الأرقام للحروف المستخدمة مقابل الحد.", ""]
for f in F:
    lim = f"{f['len']}/{f['limit']}" if f["limit"] else ""
    md += [f"## {f['title']} {('— ' + lim) if lim else ''}", ""]
    md += [f["note"], ""] if f["note"] else []
    md += ["```text", f["text"], "```", ""]
md += ["## بقية الحقول", ""] + [f"- **{k}:** {v}" for k, v in meta] + [""]
open("APP_STORE_LISTING_AR.md","w").write("\n".join(md))
for f in F: print(f["id"], f["len"], f["limit"])
