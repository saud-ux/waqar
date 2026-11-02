# أرقام الرئيسية بـ«خط ثمانية» — معاينات وتقرير (2026-11-02)

الصور هنا مرسومة من الخط (PNG) ويجوز رفعها. **ملفات الخط نفسها لا تُرفع ولا تُرسل أبدًا** حسب [ترخيصه](https://font.thmanyah.com/licenses) (القرار D15)؛ مكانها المحلي `progressive/phase-08/WaqarXcodeStarter/App/Resources/Fonts/` وهو مستثنى في `.gitignore`.

**اختيار المالك (2026-11-02): Bold بالأرقام الغربية** — [home-numbers-bold-western.png](home-numbers-bold-western.png)، للأرقام في الرئيسية فقط (D15).

أُعيد توليدها بـ:

```
python3 scripts/thmanyah_numbers_preview.py
```

| الملف | الوزن | الأرقام |
|---|---|---|
| [home-numbers-all.png](home-numbers-all.png) | الصفوف: Regular ثم Medium ثم Bold | يمين: ٠–٩، يسار: 0–9 |
| [home-numbers-regular-arabic.png](home-numbers-regular-arabic.png) · [western](home-numbers-regular-western.png) | Regular | |
| [home-numbers-medium-arabic.png](home-numbers-medium-arabic.png) · [western](home-numbers-medium-western.png) | Medium | |
| [home-numbers-bold-arabic.png](home-numbers-bold-arabic.png) · [western](home-numbers-bold-western.png) | Bold | |

العدّاد مكبّر ضعفين ليسهل الحكم عليه؛ الأحجام الفعلية في `HomeScreen.swift`: العدّاد 28 (Medium)، الأوقات 15 (SemiBold ← Bold)، النسبة 13 (Bold).

## تقرير الملفات (thmanyah Sans، الإصدار 1.003)

| PostScript | الوزن | الحجم | SHA-256 | ٠–٩ | 0–9 | الرئيسية |
|---|---|---|---|---|---|---|
| thmanyahsans-Regular | 400 | 241,292 بايت | `f45a420632384b42a37ec9b24298ddc6502faa52d55d973144779262ebc023dc` | نعم | نعم | regular |
| thmanyahsans-Medium | 500 | 242,116 بايت | `f2762ffbe17351193e3d630dd10f0c3a965e6c873998dfdeda2bd0dcad7985c6` | نعم | نعم | medium |
| thmanyahsans-Bold | 700 | 242,808 بايت | `72cc27021cc1a503e5c03b072df8b16d55c78983e5fd73a4cdf92b5a600af2f7` | نعم | نعم | bold |
| thmanyahsans-Light | 300 | 234,588 بايت | `c4286938c04ea60eb1953919cddce7b268270a825a04823a0642a044ebc7fd34` | نعم | نعم | — |
| thmanyahsans-Black | 900 | 242,168 بايت | `e846f6087a4fcf7d2eeff4bd4d1d74cf9c37c2eb92c9a14ebbbbfcb851c26b43` | نعم | نعم | — |

العائلة في كل الملفات: `thmanyah sans`. الأسماء تطابق مرشّح `WaqarBrandFont.weightKey` كما هو.

**ملاحظة مهمة:** أرقام الخط متناسبة العرض، وليس فيه خاصية الأرقام الجدولية (`tnum`)، فلا أثر لـ`.monospacedDigit()`. في Medium مقاس 28 يبلغ عرض «٣» نحو 19.5 نقطة و«١» نحو 5.8 نقطة، فيتحرك العدّاد يمينًا ويسارًا مع كل ثانية. علاجه وضع كل رقم في خانة ثابتة العرض بدل `Text(_, style: .timer)`.

## طلب إذن مكتوب من ثمانية (مسودة)

إلى: Ask@thmanyah.com
الموضوع: طلب تأكيد ترخيص استخدام «خط ثمانية» في تطبيق «وقار» لنظام iOS

> السلام عليكم ورحمة الله وبركاته،
>
> أعمل على تطبيق «وقار» لنظام iOS، وهو تطبيق لمواقيت الصلاة والأذكار والقرآن الكريم سيُنشر على App Store. وأودّ استخدام «خط ثمانية» (thmanyah Sans، الإصدار 1.003، بأوزان Regular وMedium وBold) لعرض الأرقام في الشاشة الرئيسية: العدّ التنازلي للصلاة القادمة، ومواقيت اليوم، ونسبة الختمة. وقد نزّلت الخط من font.thmanyah.com وقرأت الترخيص.
>
> أرجو التكرّم بتأكيد كتابي لأمرين:
>
> ١) **تضمين الخط في التطبيق:** ستُضمَّن ملفات الخط (OTF) داخل حزمة التطبيق المُوقَّعة لاستخدامه الداخلي فقط، ولن تُتاح للمستخدم بوصفها ملفات خطوط للتنزيل أو المشاركة. فهل يدخل ذلك في بند «تضمين برنامج الخط في … تطبيقات الجوال … فقط كجزء من منتج مُجمَّع أو مُعبّأ أو مُعَمّى»؟ وهل يلزمني إجراء إضافي حتى لا يُعدّ ذلك «إتاحة» للخط يمكن معها استخراجه؟
>
> ٢) **بناء التطبيق آليًا:** لا أملك جهاز Mac، فيُبنى التطبيق ويُوقَّع على خوادم GitHub Actions. هل تسمحون بحفظ ملفات الخط مشفّرةً في نظام بناء خاص (أسرار مشفّرة في مستودع خاص، أو تنزيلها وقت البناء من رابط رسمي على font.thmanyah.com)، لغرض واحد هو بناء هذا التطبيق، دون أي نشر أو مشاركة، مع حذفها من خادم البناء بعد كل عملية؟ وإن كان لديكم رابط تنزيل مباشر ثابت لهذا الغرض فأرجو إفادتي به.
>
> لن تُرفع ملفات الخط إلى أي مستودع أو موقع.
>
> شاكرًا لكم، ودمتم بخير.
>
> [الاسم]
> تطبيق «وقار»
