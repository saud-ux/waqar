# مقترحات تصميم وقار (2026-10-27)

مقترحات معتمدة من المالك، لم تُنفَّذ بعد في كود التطبيق. التنفيذ بعد نجاح CI للمراحل 06 و07 و08. القرارات في [DECISIONS_AR.md](DECISIONS_AR.md).

| الملف | المحتوى |
|---|---|
| `01-home.png` | الرئيسية: قبل (لقطة حقيقية من Phase 05) وبعد (مقترح) |
| `02-prayer.png` | تبويب الصلاة: خط زمني واحد بدل ست بطاقات |
| `03-reader.png` | القراءة: وضع هادئ بلا شريط تبويب |
| `04-motion.png` | الحركات: إطارات ثابتة |
| `05-dark-mode.png` | الوضع الليلي (معتمد، لون التمييز `#9FC3A9`) |
| `animations/01-prayer-performed.mp4` | تسجيل «أُدّيت» (بدون اهتزاز) |
| `animations/02-home-next-prayer.mp4` | عدّاد حيّ بالساعات والدقائق والثواني ثم دخول المغرب |
| `animations/03-quran-reader.mp4` | فتح القارئ وتقليب الصفحة |
| `animations/04-khatma-confirm.mp4` | ختم القرآن (الصفحة ٦٠٤) برسالة المالك |
| `animations/05-sky-through-the-day.mp4` | الشمس تشرق وتغرب حسب أوقات المدينة |

**ملاحظات:**
- البيانات في المقترحات توضيحية، ومعلَّمة بـ«بيانات توضيحية». نص القرآن مأخوذ من قاعدة بيانات التطبيق نفسها بخط المجمع.
- اللوحتان `01` و`02` أقدم من القرار D-1. العدّاد المعتمد بالساعات والدقائق والثواني كما في الفيديو ٢ ولوحة الوضع الليلي.
- **إعادة التوليد** (Windows، Python 3.12 مع Pillow، وGoogle Chrome، وffmpeg) من جذر المستودع:
  - `python docs/design-proposals/2026-10-27/tools/build_mockups.py . docs/design-proposals/2026-10-27`
  - `python docs/design-proposals/2026-10-27/tools/build_animations.py . docs/design-proposals/2026-10-27/animations [prayer home reader khatma sky]`
  - `python docs/design-proposals/2026-10-27/tools/build_dark.py . docs/design-proposals/2026-10-27`
  - تُنتج ملفات HTML وإطارات وسيطة كبيرة. لا تُرفع.
