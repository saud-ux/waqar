/* D267: how a change is said to the owner, before and after, with no key or code in it. */
(function () {
  'use strict';
  const N = {
    // Home and More
    prayer_times: 'مواقيت الصلاة', ramadan: 'رمضان', shortcuts: 'الأزرار الثلاثة', title: 'العنوان', friday: 'الجمعة', reading: 'وقفت هنا', progress: 'الأذكار والختمة واسم اليوم',
    verse: 'الآية', location: 'الموقع', notifications: 'التنبيهات', adhan_sound: 'صوت الأذان', umrah: 'العمرة', share_cards: 'بطاقات للمشاركة', wallet_cards: 'بطاقات المحفظة', widgets: 'الويدجت',
    language: 'اللغة', appearance: 'المظهر', lock_widget_text: 'حجم نص شاشة القفل', feedback: 'شاركنا رأيك', licenses: 'الحقوق والتراخيص', calendar: 'التقويم',
    ramadan_home_card: 'بطاقة رمضان في الرئيسية', verse_share: 'مشاركة آية اليوم', more_share_cards: 'صف بطاقات المشاركة في المزيد', dhikr_share: 'مشاركة الذكر', recitations: 'التلاوات',
    // look
    colors: 'الألوان', light: 'الفاتح', dark: 'الداكن', olive: 'الزيتوني', all: 'الكل', corners: 'تدوير الزوايا', text: 'حجم الكلام', size: 'حجم كل شي', hide: 'مخفي', new: 'علامة «جديد»',
    page: 'الخلفية', card: 'البطاقات', ink: 'الكلام', muted: 'الكلام الخافت', accent: 'اللون الأساسي', on_accent: 'الكلام فوق الأساسي', gold: 'الذهبي', soft: 'الخلفية الناعمة', track: 'الخطوط', hero_top: 'أعلى اللوحات الداكنة',
    hero_bottom: 'أسفل اللوحات الداكنة', gold_soft: 'الذهبي الفاتح', gold_ink: 'الكلام الذهبي', chip: 'الأزرار الصغيرة',
    home: 'الرئيسية', quran: 'القرآن', listening: 'الاستماع', adhkar: 'الأذكار', qibla: 'القبلة', more: 'المزيد', prayer: 'المواقيت والموقع', settings: 'الإعدادات', share: 'المشاركة', names: 'الأسماء',
    'home.brand': 'كلمة وقار فوق', 'home.bell': 'الجرس', 'home.hijri': 'التاريخ', 'home.sunrise': 'الشروق', 'home.leaf': 'ورقة المصحف الصغيرة', 'home.first_logo': 'حركة الشعار أول مرة',
    'dua.listen': 'استماع الدعاء', 'dua.copy': 'نسخ الدعاء', 'dua.share': 'مشاركة الدعاء', 'quran.marks': 'العلامات', 'quran.khatma': 'الختمة', 'reader.listen': 'زر الاستماع في المصحف', 'reader.search': 'البحث في المصحف',
    'verse.listen': 'استماع الآية', 'verse.copy': 'نسخ الآية', 'listening.sleep': 'مؤقت النوم', 'more.version': 'رقم الإصدار', 'share.snapchat': 'زر سناب', 'share.instagram': 'زر إنستقرام', 'qibla.facts': 'مربعات القبلة', 'qibla.city': 'اسم المدينة في القبلة', 'umrah.photo': 'صورة المقام',
    // defaults, numbers, lists
    reciter: 'القارئ', reader_text: 'حجم خط المصحف', adhkar_text: 'حجم الأذكار', share_font: 'خط البطاقة', share_text: 'حجم نص البطاقة', notices: 'التنبيهات اللي تبدأ مشغّلة', lock_notice: 'الصلاة القادمة على القفل',
    ramadan_notice: 'عدّاد الإفطار على القفل', settings_night: 'سماء الليل في الإعدادات', share_logo: 'الشعار على البطاقة', share_name: 'اسم وقار على البطاقة', share_friday_note: 'سطر الجمعة',
    entered_minutes: 'كم دقيقة يبقى «دخل وقت»', sleep_short: 'مؤقت النوم القصير', sleep_long: 'مؤقت النوم الطويل', controls_seconds: 'كم ثانية وتختفي أزرار المصحف', adhkar_next_seconds: 'كم ثانية وينتقل للذكر اللي بعده', iftar_minutes: 'كم دقيقة يبقى «حان الإفطار»', city_suggestions: 'عدد المدن المقترحة',
    calendar_dhikr: 'ذكر اليوم', iftar_dua: 'دعاء الإفطار', tasbih: 'السبحة السريعة', widget_morning: 'ويدجت أذكار الصباح', widget_evening: 'ويدجت أذكار المساء', share_templates: 'خلفيات البطاقات', share_fonts: 'خطوط البطاقات', order: 'الترتيب',
    // fields
    body: 'الكلام', subtitle: 'السطر الثاني', opens: 'إذا ضغطها', image: 'الصورة', hidden: 'الظهور', active: 'الظهور', link: 'الرابط', from: 'من يوم', until: 'إلى يوم', id: '', name: 'الاسم', count: 'كم مرة', source: 'المصدر', section: 'القسم', sections: 'الأقسام', entries: '', added: '',
    blocks: 'المحتوى', items: 'الأزرار', minutes: 'كم دقيقة', time: 'الوقت', days: 'الأيام', date: 'اليوم', month: 'الشهر', day: 'اليوم', base: 'رابط التلاوات', number: 'الرقم', style: 'الشكل', button: 'الزر', h: 'عنوان', p: 'فقرة', dhikr: 'الأذكار', dua: 'الأدعية', verses: 'الآيات', duas: 'الأدعية', items_: '',
    ar: '', en: 'بالإنجليزي', visible: 'ظاهرة للناس', reminder: 'التذكير', words: '', show: '', font: 'الخط', name_size: 'حجم الاسم', text_size: 'حجم الكلام', texts: 'خيارات البطاقة', first: 'الخيار الأول', strip: 'شريط الأسماء', meaning: 'المعنى', tafsir: 'التفسير', read: 'زر اقرأ في المصحف', search: 'البحث', brand: 'خيارات الشعار',
    meaningSource: 'مصدر المعنى', hadith: 'الحديث', hadithSource: 'مصدر الحديث', veil: 'تعتيم الصورة', tint: 'لون الصفحة', firstName: 'اسم أول يوم', firstDay: 'أول يوم', tafsirName: 'اسم التفسير', reviewed: 'مراجعة الشيخ', surah: 'السورة', ayah: 'الآية',
    // reminders and prayers
    adhan: 'الأذان', before_prayer: 'قبل الصلاة', iqama: 'الإقامة', after_prayer: 'بعد الصلاة', morning_adhkar: 'أذكار الصباح', evening_adhkar: 'أذكار المساء', daily_quran: 'ورد القرآن', last_third: 'الثلث الأخير', iftar: 'الإفطار',
    fajr: 'الفجر', sunrise: 'الشروق', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء',
    hijri_new_year: 'رأس السنة الهجرية', ashura: 'عاشوراء', ramadan_start: 'بداية رمضان', eid_al_fitr: 'عيد الفطر', arafah: 'يوم عرفة', eid_al_adha: 'عيد الأضحى',
    // values
    none: 'ما يفتح شي', system: 'تلقائي', second: 'الثاني', both: 'الآية والتفسير', photo_text: 'صورة وكلام', big_text: 'كلام كبير', number_title: 'رقم وعنوان',
  };
  const DAYS = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
  const ABSENT = ['title', 'body', 'subtitle', 'opens', 'link', 'image', 'from', 'until', 'active', 'hadith', 'hadithSource', 'meaning', 'meaningSource', 'date', 'minutes'];
  const own = (o, k) => Object.prototype.hasOwnProperty.call(o, k);

  /** The lines of one change: [{what, from, to}], each side {text} or {color}. `all` has {data, before, after}. */
  function lines(key, before, after, data) {
    const ids = {};
    [before, after].forEach(function walk(v) { if (Array.isArray(v)) v.forEach(walk); else if (v && typeof v === 'object') { const n = v.name || v.title || (v.text && cut(v.text)) || v.body; if (v.id !== undefined && n && !own(N, v.id)) ids[v.id] = n; Object.values(v).forEach(walk); } });
    [...data.reciters, ...data.widgets, ...data.templates, ...data.fonts].forEach((x) => { ids[x.id] = ids[x.id] || x.name; });
    data.sections.forEach((s) => { ids[s[0]] = ids[s[0]] || s[1]; });
    const dhikr = (id) => { const x = data.adhkar.find((e) => e.id === id); return x && cut(x.t); };
    const verse = (r) => { const m = /^(\d+):(\d+)$/.exec(r); return m && data.surahs[m[1] - 1] ? `سورة ${plain(data.surahs[m[1] - 1])}، الآية ${m[2]}` : null; };
    const say = (k) => (own(N, k) ? N[k] : ids[k] || dhikr(k) || verse(k) || k);
    function value(v, field) {
      if (v === undefined || v === null) return { text: ABSENT.includes(field) ? 'ما فيه' : 'الأساسي', quiet: true };
      if (field === 'firstName') return { text: ids[v] || String(v) };
      if (field === 'hidden') return { text: v ? 'مخفي' : 'ظاهر' };
      if (typeof v === 'boolean') return { text: v ? 'مشغّل' : 'مطفّى' };
      if (typeof v === 'number') return { text: ['corners', 'text', 'size', 'name_size', 'text_size', 'share_text', 'reader_text', 'veil'].includes(field) || (key === 'look') ? Math.round(v * 100) + '%' : String(v) };
      if (typeof v === 'string') {
        if (/^#[0-9a-f]{6}$/i.test(v)) return { text: v.toUpperCase(), color: v };
        if (['opens'].includes(field)) return { text: v.startsWith('page:') ? 'صفحة: ' + say(v.slice(5)) : own(N, v) ? N[v] : /^waqar:\/\/quran\/page\/(\d+)/.test(v) ? 'المصحف، صفحة ' + v.split('/').pop() : v };
        if (field === 'image' || field === 'file') return { text: 'صورة', image: v };
        return { text: ['appearance', 'adhan_sound', 'reciter', 'share_font', 'font', 'style', 'first', 'section'].includes(field) ? say(v) : v || 'فاضي' };
      }
      if (Array.isArray(v)) return { text: field === 'days' ? (v.length ? v.map((d) => DAYS[d]).join('، ') : 'كل يوم') : v.length ? v.map((x) => (typeof x === 'object' && x ? summary(x) : say(String(x)))).join('، ') : 'ولا شي' };
      return { text: summary(v) };
    }
    const summary = (x) => [x.title, x.name, x.h, x.p, x.button, x.text, x.body, x.verse && verse(x.verse), x.dhikr && dhikr(x.dhikr), x.surah && verse(x.surah + ':' + x.ayah), x.source, x.time].filter(Boolean).map(String).join(' · ') || (x.id !== undefined ? say(String(x.id)) : Object.keys(x).map((k) => `${say(k)}: ${value(x[k], k).text}`).join('، '));

    // A part that was not there at all is told field by field, so a colour shows as a colour and not inside a sentence.
    const plainObject = (v) => v && typeof v === 'object' && !Array.isArray(v);
    const open = (d) => (d.from === undefined && plainObject(d.to) && d.to.id === undefined || (!d.at && d.from === undefined && plainObject(d.to)) ? Object.keys(d.to).filter((k) => k !== 'id').flatMap((k) => open({ at: `${d.at}/${k}`, from: undefined, to: d.to[k] })) : [d]);
    return WaqarRules.diff(before === null ? undefined : before, after === null ? undefined : after).flatMap(open).slice(0, 60).map((d) => {
      const steps = split(d.at).slice(key === 'names_list' && d.at.startsWith('/names/') ? 1 : 0), field = steps[steps.length - 1];
      if (d.order) return { what: join(steps.map(say)) || 'الترتيب', from: { text: d.from.map(say).join('، ') }, to: { text: d.to.map(say).join('، ') } };
      if (key === 'strings' && steps.length === 2) return { what: steps[0] === 'en' ? 'بالإنجليزي' : '', from: d.from === undefined ? { text: steps[0] === 'en' ? data.words[steps[1]] || steps[1] : shown(steps[1]) } : value(d.from), to: d.to === undefined ? { text: steps[0] === 'en' ? data.words[steps[1]] || steps[1] : shown(steps[1]) } : value(d.to) };
      return { what: join(steps.map(say)), from: value(d.from, field), to: value(d.to, field), gone: d.to === undefined && !(field in N && steps.length > 1 && !/^\d+$/.test(field)) };
    }).flat();
  }
  /* A path as rules.js writes it: "/ar/كلمة / كلمة" has slashes inside a word only for `strings`, which has two steps. */
  function split(at) { if (!at) return []; const m = /^\/(ar|en)\/([\s\S]*)$/.exec(at); return m ? [m[1], m[2]] : at.split('/').slice(1).filter((x) => x !== ''); }
  const join = (a) => a.filter(Boolean).join('، ');
  /* A key such as «الآن|نسبي» carries a note after the bar that people never see. */
  const shown = (word) => word.replace(/\|[^|]*$/, '');
  const cut = (t) => { t = String(t || '').replace(/\s+/g, ' ').trim(); return t.length > 60 ? t.slice(0, 58) + '…' : t; };
  const plain = (t) => t.replace(/[\u064b-\u065f\u0670\u06d6-\u06ed\u0640]/g, '');

  window.WaqarWords = { lines, name: (k) => N[k] || k, cut, plain };
})();
