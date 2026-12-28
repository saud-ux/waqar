/* D267: the agreed shape of every setting the apps read (docs/backend/app-config), for the pages «المساعد» and «الأسماء».
   The apps ignore what is wrong and say nothing; here every such thing is an error with its reason, so neither the owner
   nor the assistant publishes something that would not show. No page and no network here: node runs it in the tests. */
(function (root) {
  'use strict';
  const HTTPS = /^https:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?([/?#]\S*)?$/, FILE = /^[A-Za-z0-9._/-]{1,120}$/, HEX = /^#[0-9A-Fa-f]{6}$/;
  const TIME = /^([01][0-9]|2[0-3]):[0-5][0-9]$/, DAY = /^\d{4}-\d{2}-\d{2}$/;
  const PLACES = ['none', 'quran', 'adhkar', 'qibla', 'prayer_times', 'ramadan', 'umrah', 'share_cards', 'wallet_cards', 'notifications',
    'adhan_sound', 'calendar', 'widgets', 'location', 'names'];
  const PAGES = ['home', 'quran', 'listening', 'adhkar', 'qibla', 'more', 'prayer', 'settings', 'ramadan', 'umrah', 'calendar', 'share', 'names', 'widgets'];
  const HOME = ['prayer_times', 'ramadan', 'shortcuts', 'title', 'friday', 'reading', 'progress', 'verse'];
  const MORE = ['prayer_times', 'location', 'notifications', 'adhan_sound', 'ramadan', 'umrah', 'share_cards', 'wallet_cards', 'widgets',
    'language', 'appearance', 'lock_widget_text', 'feedback', 'licenses', 'calendar'];
  const NOTICES = ['adhan', 'before_prayer', 'iqama', 'after_prayer', 'morning_adhkar', 'evening_adhkar', 'daily_quran', 'last_third', 'friday', 'iftar'];
  const FEATURES = ['ramadan_home_card', 'verse_share', 'more_share_cards', 'umrah', 'ramadan', 'share_cards', 'wallet_cards', 'dhikr_share', 'feedback', 'recitations'];
  const PRAYERS = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
  const PARTS = ['strip', 'date', 'meaning', 'verse', 'tafsir', 'read', 'reminder', 'share', 'search', 'all', 'brand'];
  const CARD = ['ayah', 'tafsir', 'both', 'none'];

  /* What each key is called, and how careful to be with it: religious text, or something that changes worship. */
  const KEYS = {
    home_sections: { name: 'ترتيب الرئيسية' }, announcement: { name: 'رسالة داخل التطبيق' }, features: { name: 'المميزات' },
    strings: { name: 'كلام التطبيق' }, tajweed_button: { name: 'زر التجويد' }, more_rows: { name: 'قائمة المزيد' }, pages: { name: 'صفحاتك' },
    adhkar: { name: 'الأذكار', care: 'faith' }, share_texts: { name: 'نصوص المشاركة' }, daily: { name: 'آية ودعاء اليوم' },
    occasions: { name: 'المناسبات' }, reciters: { name: 'القرّاء' }, reminders: { name: 'التنبيهات' }, custom_reminders: { name: 'تنبيهاتك' },
    prayer_offsets: { name: 'فرق مواقيت الصلاة', care: 'worship' }, colors: { name: 'الألوان الأساسية' }, panel_widget: { name: 'ويدجت من وقار' },
    look: { name: 'الشكل والأحجام' }, defaults: { name: 'الاختيارات الأولى' }, numbers: { name: 'الأرقام' }, lists: { name: 'القوائم الصغيرة' },
    adhan_sounds: { name: 'المؤذنين' }, names_of_allah: { name: 'أسماء الله الحسنى' }, names_list: { name: 'قائمة الأسماء', care: 'faith' },
  };

  const isObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
  const slots = (s) => (String(s).match(/\{\}/g) || []).length;
  function lum(hex) {
    const n = parseInt(hex.slice(1), 16);
    const c = [16, 8, 0].map((s) => ((n >> s) & 255) / 255).map((x) => (x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4));
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
  }
  function contrast(a, b) { const [x, y] = [lum(a), lum(b)]; return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); }

  /* Collects what is wrong, each with its place. */
  class Check {
    constructor(data) { this.d = data; this.bad = []; }
    no(at, why) { this.bad.push((at ? at + ': ' : '') + why); return false; }
    object(v, at, fields) {
      if (!isObject(v)) return this.no(at, 'must be an object');
      for (const k of Object.keys(v)) if (!fields.includes(k)) this.no(at, `unknown field "${k}"; known: ${fields.join(', ')}`);
      return true;
    }
    list(v, at, max) { return !Array.isArray(v) ? this.no(at, 'must be a list') : v.length > max ? this.no(at, `at most ${max} items`) : true; }
    text(v, at, max, need) {
      if (v === undefined) return need ? this.no(at, 'is required') : true;
      if (typeof v !== 'string') return this.no(at, 'must be text');
      if (need && !v.trim()) return this.no(at, 'is empty');
      return v.length <= max || this.no(at, `is ${v.length} characters, at most ${max}`);
    }
    flag(v, at) { return v === undefined || typeof v === 'boolean' || this.no(at, 'must be true or false'); }
    number(v, at, min, max, whole) {
      if (v === undefined) return true;
      return (typeof v === 'number' && v >= min && v <= max && (!whole || Number.isInteger(v))) || this.no(at, `must be a ${whole ? 'whole ' : ''}number from ${min} to ${max}`);
    }
    one(v, at, options) { return v === undefined || options.includes(v) || this.no(at, `"${v}" is not one of: ${options.join(', ')}`); }
    match(v, at, re, what) { return v === undefined || (typeof v === 'string' && re.test(v)) || this.no(at, `must be ${what}`); }
    file(v, at) { return v === undefined || (typeof v === 'string' && FILE.test(v) && !v.includes('..')) || this.no(at, 'must be the path of an uploaded file'); }
    day(v, at) { return v === undefined || (typeof v === 'string' && DAY.test(v) && !isNaN(Date.parse(v))) || this.no(at, 'must be a day like 2027-02-01'); }
    opens(v, at, pages) {
      if (v === undefined || PLACES.includes(v)) return true;
      if (typeof v !== 'string') return this.no(at, 'must be text');
      if (/^page:[a-z0-9-]{1,40}$/.test(v)) return !pages || pages.includes(v.slice(5)) || this.no(at, `there is no page "${v.slice(5)}"`);
      if (/^waqar:\/\/(quran\/resume|quran\/page\/([1-9]|[1-9]\d|[1-5]\d\d|60[0-4])|adhkar\/(morning|evening|afterPrayer)|prayer\/times|qibla|more|home|quran|adhkar)$/.test(v)) return true;
      return (HTTPS.test(v) && v.length <= 500) || this.no(at, `"${v}" opens nothing; use one of ${PLACES.join(', ')}, page:<id>, waqar://quran/page/<1-604>, or an https:// address`);
    }
    verse(v, at) {
      const m = typeof v === 'string' && /^(\d{1,3}):(\d{1,3})$/.exec(v);
      return (m && +m[2] >= 1 && +m[2] <= (this.d.ayahs[+m[1] - 1] || 0)) || this.no(at, `"${v}" is not a verse (surah:ayah)`);
    }
    dhikr(v, at) { return this.dhikrs().has(v) || this.no(at, `there is no dhikr with the id "${v}"`); }
    dhikrs() {
      const added = (this.d.rows && this.d.rows.adhkar && this.d.rows.adhkar.added) || [];
      return this.ids || (this.ids = new Map(this.d.adhkar.map((x) => [x.id, x]).concat(added.map((x) => [x.id, x]))));
    }
    unique(list, at, id) { const seen = new Set(); list.forEach((x, i) => { const k = id(x); if (seen.has(k)) this.no(`${at}[${i}]`, `"${k}" is there twice`); seen.add(k); }); }
  }

  const RULES = {
    home_sections(c, v) {
      if (!c.list(v, '', 60)) return;
      v.forEach((x, i) => {
        const at = `[${i}]`, card = x && /^card-[a-z0-9-]{1,40}$/.test(x.id || '');
        if (!c.object(x, at, card ? ['id', 'title', 'body', 'image', 'opens', 'hidden'] : x && x.id === 'shortcuts' ? ['id', 'hidden', 'items'] : ['id', 'hidden'])) return;
        c.flag(x.hidden, at + '.hidden');
        if (!card) { c.one(x.id, at + '.id', HOME); if (x.items !== undefined && c.list(x.items, at + '.items', 3)) { if (!x.items.length) c.no(at + '.items', 'at least one'); x.items.forEach((t, j) => c.one(t, `${at}.items[${j}]`, ['quran', 'adhkar', 'qibla'])); } return; }
        c.text(x.title, at + '.title', 60); c.text(x.body, at + '.body', 400); c.file(x.image, at + '.image'); c.opens(x.opens, at + '.opens', pages(c));
        if (!(x.title || '').trim() && !(x.body || '').trim()) c.no(at, 'needs a title or a body');
      });
      c.unique(v, '', (x) => x && x.id);
      if (!v.some((x) => x && HOME.slice(0, 4).includes(x.id)) && v.some((x) => x && /^card-/.test(x.id))) c.no('', 'cards show only when the list also names prayer_times, shortcuts, title and the others');
    },
    announcement(c, v) {
      if (!c.object(v, '', ['id', 'active', 'title', 'body', 'link', 'opens', 'image', 'from', 'until'])) return;
      if (typeof v.id !== 'string' || !/^[A-Za-z0-9._-]{1,64}$/.test(v.id)) c.no('id', 'is required: 1–64 of A–Z a–z 0–9 . _ -');
      if (typeof v.active !== 'boolean') c.no('active', 'must be true or false');
      c.text(v.title, 'title', 80); c.text(v.body, 'body', 400); c.file(v.image, 'image'); c.day(v.from, 'from'); c.day(v.until, 'until'); c.opens(v.opens, 'opens', pages(c));
      if (v.link !== undefined && !(typeof v.link === 'string' && HTTPS.test(v.link))) c.no('link', 'must start with https://');
      if (v.active && !(v.title || '').trim() && !(v.body || '').trim()) c.no('', 'an active announcement needs a title or a body');
      if (v.from && v.until && v.from > v.until) c.no('until', 'is before from');
    },
    features(c, v) { if (c.object(v, '', FEATURES)) for (const k in v) c.flag(v[k], k); },
    tajweed_button(c, v) { if (typeof v !== 'boolean') c.no('', 'must be true or false'); },
    strings(c, v) {
      if (!c.object(v, '', ['ar', 'en'])) return;
      const own = new Set(ownersTexts(c.d.rows || {}));
      for (const lang in v) {
        if (!isObject(v[lang])) { c.no(lang, 'must be an object'); continue; }
        if (Object.keys(v[lang]).length > 2000) c.no(lang, 'at most 2000 words');
        for (const k in v[lang]) {
          const at = `${lang}["${k}"]`, w = v[lang][k];
          if (!(k in c.d.words) && !(lang === 'en' && own.has(k))) c.no(at, 'the app has no such text; find it first, the key is its exact Arabic');
          if (/^surah\./.test(k)) c.no(at, 'surah names never change');
          if (c.text(w, at, 300, true) && slots(w) !== slots(k)) c.no(at, `must keep ${slots(k)} {} as the app's own text has`);
        }
      }
    },
    more_rows(c, v) {
      if (!c.list(v, '', 60)) return;
      v.forEach((x, i) => {
        const at = `[${i}]`, link = x && /^link-[a-z0-9-]{1,60}$/.test(x.id || '');
        if (!c.object(x, at, link ? ['id', 'title', 'subtitle', 'opens', 'hidden'] : ['id', 'title', 'subtitle', 'hidden'])) return;
        if (!link) c.one(x.id, at + '.id', MORE);
        c.text(x.title, at + '.title', 60, link); c.text(x.subtitle, at + '.subtitle', 80); c.flag(x.hidden, at + '.hidden'); c.opens(x.opens, at + '.opens', pages(c));
        if (x.hidden && ['location', 'notifications', 'licenses'].includes(x.id)) c.no(at, 'this row cannot be hidden');
      });
      c.unique(v, '', (x) => x && x.id);
    },
    pages(c, v) {
      if (!c.list(v, '', 20)) return;
      v.forEach((p, i) => {
        const at = `[${i}]`; if (!c.object(p, at, ['id', 'title', 'hidden', 'blocks'])) return;
        if (!/^[a-z0-9-]{1,40}$/.test(p.id || '')) c.no(at + '.id', 'must be 1–40 of a–z 0–9 -');
        c.text(p.title, at + '.title', 60, true); c.flag(p.hidden, at + '.hidden');
        if (!c.list(p.blocks, at + '.blocks', 30)) return;
        p.blocks.forEach((b, j) => {
          const w = `${at}.blocks[${j}]`; if (!isObject(b)) return c.no(w, 'must be an object');
          if ('h' in b) c.text(b.h, w + '.h', 120, true); else if ('p' in b) c.text(b.p, w + '.p', 1200, true);
          else if ('image' in b) c.file(b.image, w + '.image'); else if ('button' in b) { c.text(b.button, w + '.button', 60, true); c.opens(b.opens, w + '.opens', v.map((q) => q && q.id)); }
          else if ('verse' in b) c.verse(b.verse, w + '.verse'); else if ('dhikr' in b) c.dhikr(b.dhikr, w + '.dhikr');
          else c.no(w, 'must have one of: h, p, image, button, verse, dhikr');
        });
      });
      c.unique(v, '', (x) => x && x.id);
    },
    adhkar(c, v) {
      if (!c.object(v, '', ['sections', 'entries', 'order', 'added'])) return;
      const secs = c.d.sections.map((s) => s[0]);
      if (v.sections !== undefined && c.list(v.sections, 'sections', 12)) v.sections.forEach((s, i) => { if (c.object(s, `sections[${i}]`, ['id', 'title', 'hidden'])) { c.one(s.id, `sections[${i}].id`, secs); c.text(s.title, `sections[${i}].title`, 60); c.flag(s.hidden, `sections[${i}].hidden`); } });
      c.ids = new Map(c.d.adhkar.map((x) => [x.id, x]).concat((Array.isArray(v.added) ? v.added : []).map((x) => [x && x.id, x])));
      if (v.entries !== undefined && !isObject(v.entries)) c.no('entries', 'must be an object');
      else for (const id in v.entries || {}) {
        const at = `entries.${id}`, e = v.entries[id]; if (!c.dhikr(id, at) || !c.object(e, at, ['count', 'hidden', 'text', 'source'])) continue;
        c.number(e.count, at + '.count', 1, 100, true); c.flag(e.hidden, at + '.hidden'); c.text(e.text, at + '.text', 1500); c.text(e.source, at + '.source', 300);
        if (e.text !== undefined && c.ids.get(id).q) c.no(at + '.text', 'this dhikr has Quran in it, so its text never changes');
      }
      if (v.order !== undefined && !isObject(v.order)) c.no('order', 'must be an object');
      else for (const s in v.order || {}) { c.one(s, 'order', secs); if (c.list(v.order[s], `order.${s}`, 200)) v.order[s].forEach((id) => c.dhikr(id, `order.${s}`)); }
      if (v.added !== undefined && c.list(v.added, 'added', 200)) v.added.forEach((a, i) => {
        const at = `added[${i}]`; if (!c.object(a, at, ['id', 'section', 'text', 'count', 'source'])) return;
        if (!/^x-[a-z0-9-]{1,40}$/.test(a.id || '')) c.no(at + '.id', 'must be x- then a–z 0–9 -');
        if (a.section === undefined) c.no(at + '.section', 'is required'); c.one(a.section, at + '.section', secs);
        c.text(a.text, at + '.text', 1500, true); c.text(a.source, at + '.source', 300, true);
        if (a.count === undefined) c.no(at + '.count', 'is required'); c.number(a.count, at + '.count', 1, 100, true);
      });
    },
    share_texts(c, v) {
      if (!c.object(v, '', ['dua', 'dhikr', 'friday'])) return;
      for (const k in v) if (c.list(v[k], k, 60)) { if (!v[k].length) c.no(k, 'an empty list is ignored; remove the field to go back to the app\'s own'); v[k].forEach((x) => (/:/.test(x) ? c.verse(x, k) : c.dhikr(x, k))); }
    },
    daily(c, v) { if (c.object(v, '', ['verses', 'duas'])) for (const k in v) if (c.list(v[k], k, 400)) { if (!v[k].length) c.no(k, 'cannot be empty'); v[k].forEach((x) => c.verse(x, k)); } },
    occasions(c, v) {
      const own = ['hijri_new_year', 'ashura', 'ramadan_start', 'eid_al_fitr', 'arafah', 'eid_al_adha'];
      if (!c.list(v, '', 60)) return;
      v.forEach((x, i) => {
        const at = `[${i}]`, mine = x && /^o-[a-z0-9-]{1,40}$/.test(x.id || ''); if (!c.object(x, at, ['id', 'title', 'month', 'day', 'hidden'])) return;
        if (!mine) c.one(x.id, at + '.id', own);
        c.text(x.title, at + '.title', 60, mine); c.number(x.month, at + '.month', 1, 12, true); c.number(x.day, at + '.day', 1, 30, true); c.flag(x.hidden, at + '.hidden');
        if (mine && (x.month === undefined || x.day === undefined)) c.no(at, 'needs month and day (Hijri)');
        if (!mine && x.hidden !== true && (x.month !== undefined || x.day !== undefined)) c.no(at, 'the date of the app\'s own occasions does not change');
      });
      c.unique(v, '', (x) => x && x.id);
    },
    reciters(c, v) {
      if (!c.list(v, '', 60)) return;
      v.forEach((x, i) => {
        const at = `[${i}]`, mine = x && /^r-[a-z0-9-]{1,40}$/.test(x.id || ''); if (!c.object(x, at, ['id', 'name', 'hidden', 'image', 'base'])) return;
        if (!mine) c.one(x.id, at + '.id', c.d.reciters.map((r) => r.id));
        c.text(x.name, at + '.name', 60, mine); c.flag(x.hidden, at + '.hidden'); c.file(x.image, at + '.image');
        if (mine ? !/^https:\/\/([a-z0-9-]+\.)*mp3quran\.net\/[^\s?#]*\/$/.test(x.base || '') : x.base !== undefined) c.no(at + '.base', mine ? 'must be an https mp3quran.net address ending with /' : 'only for a new reciter');
      });
      c.unique(v, '', (x) => x && x.id);
      if (c.d.reciters.every((r) => v.some((x) => x && x.id === r.id && x.hidden)) && !v.some((x) => x && !x.hidden)) c.no('', 'at least one reciter must show');
    },
    reminders(c, v) {
      if (!c.object(v, '', NOTICES)) return;
      const minutes = ['before_prayer', 'iqama', 'morning_adhkar', 'evening_adhkar', 'last_third'], times = ['daily_quran', 'friday'];
      for (const k in v) if (c.object(v[k], k, ['title', 'body', 'minutes', 'time'])) {
        c.text(v[k].title, k + '.title', 60); c.text(v[k].body, k + '.body', 400); c.number(v[k].minutes, k + '.minutes', 0, 120, true); c.match(v[k].time, k + '.time', TIME, 'a time like 08:30');
        if (v[k].minutes !== undefined && !minutes.includes(k)) c.no(k + '.minutes', `only for ${minutes.join(', ')}`);
        if (v[k].time !== undefined && !times.includes(k)) c.no(k + '.time', `only for ${times.join(', ')}`);
      }
    },
    custom_reminders(c, v) {
      if (!c.list(v, '', 10)) return;
      v.forEach((x, i) => {
        const at = `[${i}]`; if (!c.object(x, at, ['id', 'title', 'body', 'time', 'days', 'active', 'date'])) return;
        if (!/^c-[a-z0-9-]{1,40}$/.test(x.id || '')) c.no(at + '.id', 'must be c- then a–z 0–9 -');
        c.text(x.title, at + '.title', 60, true); c.text(x.body, at + '.body', 400, true); c.flag(x.active, at + '.active'); c.day(x.date, at + '.date');
        if (x.time === undefined) c.no(at + '.time', 'is required'); c.match(x.time, at + '.time', TIME, 'a time like 08:30');
        if (x.days !== undefined && c.list(x.days, at + '.days', 7)) x.days.forEach((d) => c.number(d, at + '.days', 0, 6, true));
      });
      c.unique(v, '', (x) => x && x.id);
    },
    prayer_offsets(c, v) { if (c.object(v, '', PRAYERS)) for (const k in v) c.number(v[k], k, -3, 3, true); },
    colors(c, v) {
      if (!c.object(v, '', ['light', 'dark'])) return;
      const names = ['accent', 'gold', 'page', 'ink'];
      for (const look in v) if (c.object(v[look], look, names)) {
        for (const k in v[look]) c.match(v[look][k], `${look}.${k}`, HEX, 'a colour like #254D32');
        const own = (n) => (HEX.test(v[look][n] || '') ? v[look][n] : c.d.tokens[n][look === 'light' ? 0 : 1]);
        if (contrast(own('ink'), own('page')) < 4.5) c.no(look, `the words would be hard to read on the page (${contrast(own('ink'), own('page')).toFixed(1)}:1, at least 4.5:1)`);
      }
    },
    panel_widget(c, v) {
      if (!c.object(v, '', ['style', 'title', 'body', 'number', 'image', 'opens'])) return;
      if (v.style === undefined) c.no('style', 'is required'); c.one(v.style, 'style', ['photo_text', 'big_text', 'number_title']);
      c.text(v.title, 'title', 40); c.text(v.body, 'body', 120); c.text(v.number, 'number', 8); c.file(v.image, 'image'); c.opens(v.opens, 'opens', pages(c));
    },
    adhan_sounds(c, v) {
      if (!c.list(v, '', 12)) return;
      v.forEach((x, i) => { const at = `[${i}]`; if (!c.object(x, at, ['id', 'name', 'hidden', 'file', 'seconds'])) return; if (!/^[a-z0-9-]{1,40}$/.test(x.id || '')) c.no(at + '.id', 'is not an id'); c.text(x.name, at + '.name', 40, !!x.file); c.flag(x.hidden, at + '.hidden');
        const before = ((c.d.rows || {}).adhan_sounds || []).find((y) => y.id === x.id); if (x.file !== undefined && (!before || before.file !== x.file)) c.no(at + '.file', 'a recording is added from «المؤذنين»'); });
      c.unique(v, '', (x) => x && x.id);
    },
    look(c, v) {
      if (!c.object(v, '', ['colors', 'corners', 'text', 'size', 'hide', 'new'])) return;
      const LOOKS = { light: [0], dark: [1], olive: [2], all: [0, 1, 2] };
      if (v.colors !== undefined && c.object(v.colors, 'colors', Object.keys(LOOKS))) for (const look in v.colors) {
        const m = v.colors[look], at = 'colors.' + look; if (!isObject(m)) { c.no(at, 'must be an object'); continue; }
        if (Object.keys(m).length > 200) c.no(at, 'at most 200 colours');
        const to = {}; let fine = true;
        for (const k in m) {
          if (!c.match(m[k], `${at}.${k}`, HEX, 'a colour like #254D32')) { fine = false; continue; }
          if (c.d.tokens[k] && look !== 'all') to[c.d.tokens[k][LOOKS[look][0]].toUpperCase()] = m[k];
          else if (HEX.test(k)) to[k.toUpperCase()] = m[k];
          else { fine = false; c.no(`${at}.${k}`, look === 'all' ? 'here only a colour of the app such as #D6A954; names go under light, dark or olive' : `unknown; names: ${Object.keys(c.d.tokens).join(', ')}, or a colour of the app such as #2B5A3C`); }
        }
        if (fine) for (const i of LOOKS[look]) {
          const s = (n) => to[c.d.tokens[n][i].toUpperCase()] || c.d.tokens[n][i];
          for (const [a, b, least] of [['ink', 'page', 4.5], ['ink', 'card', 4.5], ['muted', 'page', 3], ['muted', 'card', 3], ['on_accent', 'accent', 4.5]])
            if (contrast(s(a), s(b)) < least) c.no(at, `${a} on ${b} would be hard to read (${contrast(s(a), s(b)).toFixed(1)}:1, at least ${least}:1), so the app would ignore this look`);
        }
      }
      c.number(v.corners, 'corners', 0, 2);
      for (const [k, min, max] of [['text', 0.8, 1.4], ['size', 0.85, 1.2]]) if (v[k] !== undefined && c.object(v[k], k, ['all', ...PAGES])) for (const p in v[k]) c.number(v[k][p], `${k}.${p}`, min, max);
      if (v.hide !== undefined && c.list(v.hide, 'hide', 60)) v.hide.forEach((x) => c.one(x, 'hide', c.d.parts));
      if (v.new !== undefined && c.list(v.new, 'new', 60)) v.new.forEach((x) => c.one(x, 'new', ['widgets', ...c.d.reciters.map((r) => r.id), ...(((c.d.rows || {}).reciters || []).map((r) => r.id))]));
    },
    defaults(c, v) {
      const flags = ['lock_notice', 'ramadan_notice', 'settings_night', 'share_logo', 'share_name', 'share_friday_note'];
      if (!c.object(v, '', ['appearance', 'adhan_sound', 'reciter', 'reader_text', 'adhkar_text', 'share_font', 'share_text', 'notices', ...flags])) return;
      c.one(v.appearance, 'appearance', ['system', 'light', 'dark', 'olive']); c.one(v.adhan_sound, 'adhan_sound', ['first', 'second', 'system']);
      c.one(v.reciter, 'reciter', [...c.d.reciters.map((r) => r.id), ...(((c.d.rows || {}).reciters || []).map((r) => r.id))]);
      c.one(v.reader_text, 'reader_text', [0.88, 1, 1.15, 1.3]); c.one(v.adhkar_text, 'adhkar_text', [0, 1, 2, 3]);
      c.one(v.share_font, 'share_font', c.d.fonts.map((f) => f.id)); c.number(v.share_text, 'share_text', 0.8, 1.5);
      if (v.notices !== undefined && c.list(v.notices, 'notices', 10)) v.notices.forEach((n) => c.one(n, 'notices', NOTICES));
      flags.forEach((f) => c.flag(v[f], f));
    },
    numbers(c, v) { if (c.object(v, '', Object.keys(c.d.numbers))) for (const k in v) c.number(v[k], k, c.d.numbers[k][1], c.d.numbers[k][2]); },
    lists(c, v) {
      const adhkar = ['calendar_dhikr', 'iftar_dua', 'tasbih', 'widget_morning', 'widget_evening'], orders = { share_templates: 'templates', share_fonts: 'fonts', widgets: 'widgets' };
      if (!c.object(v, '', [...adhkar, ...Object.keys(orders)])) return;
      for (const k of adhkar) if (v[k] !== undefined && c.list(v[k], k, 60)) v[k].forEach((x) => { if (c.dhikr(x, k)) { const e = c.dhikrs().get(x); if (e.q) c.no(k, `"${x}" has Quran in it; this list takes other adhkar`); if (/^widget_/.test(k) && (e.sec || e.section) !== k.slice(7)) c.no(k, `"${x}" is not in the ${k.slice(7)} adhkar`); } });
      for (const k in orders) if (v[k] !== undefined && c.object(v[k], k, ['order', 'hide'])) {
        const ids = c.d[orders[k]].map((x) => x.id);
        for (const f in v[k]) if (c.list(v[k][f], `${k}.${f}`, 200)) v[k][f].forEach((x) => (k === 'share_templates' && /^remote-/.test(x)) || c.one(x, `${k}.${f}`, ids));
        if (ids.every((x) => (v[k].hide || []).includes(x))) c.no(k, 'at least one must show');
      }
    },
    names_of_allah(c, v) {
      if (!c.object(v, '', ['file', 'visible', 'home', 'reminder', 'words', 'show', 'font', 'name_size', 'text_size', 'card'])) return;
      c.file(v.file, 'file'); c.flag(v.visible, 'visible'); c.flag(v.home, 'home');
      if (v.reminder !== undefined && c.object(v.reminder, 'reminder', ['title', 'body', 'time'])) { c.text(v.reminder.title, 'reminder.title', 60); c.text(v.reminder.body, 'reminder.body', 400); c.match(v.reminder.time, 'reminder.time', TIME, 'a time like 08:30'); }
      if (v.words !== undefined) { if (!isObject(v.words)) c.no('words', 'must be an object'); else for (const k in v.words) { if (!(k in c.d.words)) c.no(`words["${k}"]`, 'the app has no such text'); if (c.text(v.words[k], `words["${k}"]`, 300, true) && slots(k) !== slots(v.words[k])) c.no(`words["${k}"]`, `must keep ${slots(k)} {}`); } }
      if (v.show !== undefined && c.object(v.show, 'show', PARTS)) for (const k in v.show) c.flag(v.show[k], 'show.' + k);
      c.one(v.font, 'font', c.d.fonts.map((f) => f.id)); c.number(v.name_size, 'name_size', 0.6, 1.5); c.number(v.text_size, 'text_size', 0.6, 1.5);
      if (v.card !== undefined && c.object(v.card, 'card', ['texts', 'first'])) { if (v.card.texts !== undefined && c.list(v.card.texts, 'card.texts', 4)) v.card.texts.forEach((x) => c.one(x, 'card.texts', CARD)); c.one(v.card.first, 'card.first', CARD); }
    },
    names_list(c, v) {
      if (!isObject(v)) return c.no('', 'must be an object');
      if (typeof v.reviewed !== 'boolean') c.no('reviewed', 'must be true or false');
      c.text(v.tafsirName, 'tafsirName', 80, true); c.text(v.title, 'title', 60); if (v.firstDay === undefined) c.no('firstDay', 'is required'); c.day(v.firstDay, 'firstDay');
      if (!c.list(v.names, 'names', 150)) return;
      v.names.forEach((n, i) => {
        const at = `names[id:${n && n.id}]`; if (!isObject(n)) return c.no(`names[${i}]`, 'must be an object');
        if (!Number.isInteger(n.id)) c.no(at + '.id', 'must be a whole number');
        c.text(n.name, at + '.name', 60, true); c.text(n.meaning, at + '.meaning', 300); c.text(n.meaningSource, at + '.meaningSource', 160); c.text(n.hadith, at + '.hadith', 1500); c.text(n.hadithSource, at + '.hadithSource', 200);
        c.file(n.image, at + '.image'); c.number(n.veil, at + '.veil', 0, 0.9); c.match(n.tint, at + '.tint', HEX, 'a colour like #0D1A15'); c.flag(n.hidden, at + '.hidden');
        if (n.meaningSurah !== undefined) c.verse(`${n.meaningSurah}:${n.meaningAyah}`, at + '.meaningSurah');
        if (n.verses !== undefined && c.list(n.verses, at + '.verses', 40)) n.verses.forEach((x, j) => { if (c.object(x, `${at}.verses[${j}]`, ['surah', 'ayah', 'tafsir'])) { c.verse(`${x.surah}:${x.ayah}`, `${at}.verses[${j}]`); if (typeof x.tafsir !== 'string' || x.tafsir.length > 4000) c.no(`${at}.verses[${j}].tafsir`, 'must be text up to 4000 characters'); } });
        if ((n.hadith || '').trim() && !(n.hadithSource || '').trim()) c.no(at + '.hadithSource', 'a hadith needs its source');
        if (!n.image && !n.photo) c.no(at + '.image', 'a new name needs a photo');
      });
      c.unique(v.names, 'names', (x) => x && x.id);
      const shown = v.names.filter((n) => n && !n.hidden && (n.name || '').trim());
      if (shown.length < 2) c.no('names', 'at least two names must show');
      if (!v.names.some((n) => n && n.id === v.firstName)) c.no('firstName', 'must be the id of a name');
    },
  };
  function pages(c) { const p = (c.d.rows || {}).pages; return Array.isArray(p) ? p.map((x) => x && x.id) : []; }

  /* Every text the owner wrote in a setting shown to people: these may have an English word in `strings`. */
  function ownersTexts(rows) {
    const out = [], add = (...t) => t.forEach((x) => typeof x === 'string' && x.trim() && out.push(x));
    if (rows.announcement) add(rows.announcement.title, rows.announcement.body);
    (rows.home_sections || []).forEach((x) => add(x.title, x.body)); (rows.more_rows || []).forEach((x) => add(x.title, x.subtitle));
    (rows.pages || []).forEach((p) => { add(p.title); (p.blocks || []).forEach((b) => add(b.h, b.p, b.button)); });
    return out;
  }

  /** What is wrong with `value` for `key`; empty when the apps would take all of it. `data` is app.json and `rows` the settings now. */
  function check(key, value, data) {
    if (!RULES[key]) return [`${key} is not a setting that can be changed here`];
    const c = new Check(data);
    try { RULES[key](c, value); } catch (e) { c.no('', 'has the wrong shape'); }
    return c.bad.slice(0, 12);
  }

  /** One step of a path: a field's name, a place in a list, "id:…" for the item with that id, "-" for the end of a list. */
  function find(list, step) {
    if (typeof step === 'number') return step;
    if (/^\d+$/.test(step)) return +step;
    if (step === '-') return list.length;
    if (/^id:/.test(step)) return list.findIndex((x) => x && String(x.id) === step.slice(3));
    return -1;
  }

  /** `value` after `ops`, each {op: set|remove|insert|move, path: […], value, to}; throws what is wrong. The original is not touched. */
  function apply(value, ops) {
    let out = value === undefined || value === null ? null : JSON.parse(JSON.stringify(value));
    for (const { op, path, value: v, to } of ops) {
      if (!Array.isArray(path)) throw new Error('path must be a list');
      const say = JSON.stringify(path);
      if (path.some((s) => ['__proto__', 'constructor', 'prototype'].includes(s))) throw new Error(`${say} is not a path`);
      if (!path.length) { if (op !== 'set') throw new Error('an empty path takes only "set"'); out = v; continue; }
      if (out === null) out = typeof path[0] === 'number' || path[0] === '-' ? [] : {};
      let at = out;
      path.slice(0, -1).forEach((step, i) => {
        if (Array.isArray(at)) { const n = find(at, step); if (n < 0 || n >= at.length) throw new Error(`${say}: nothing at ${JSON.stringify(step)}`); at = at[n]; }
        else if (isObject(at)) { if (at[step] === undefined) at[step] = path[i + 1] === '-' || typeof path[i + 1] === 'number' ? [] : {}; at = at[step]; }
        else throw new Error(`${say}: ${JSON.stringify(step)} is inside a text or a number`);
      });
      const last = path[path.length - 1];
      if (Array.isArray(at)) {
        const n = find(at, last);
        if (n < 0 || n > at.length || (n === at.length && op !== 'insert' && !(op === 'set' && last === '-'))) throw new Error(`${say}: nothing at ${JSON.stringify(last)}`);
        if (op === 'set') at[n] = v; else if (op === 'insert') at.splice(n, 0, v); else if (op === 'remove') at.splice(n, 1);
        else if (op === 'move') { if (!Number.isInteger(to) || to < 0 || to >= at.length) throw new Error(`"to" must be a place from 0 to ${at.length - 1}`); at.splice(to, 0, at.splice(n, 1)[0]); }
        else throw new Error(`unknown op "${op}"`);
      } else if (isObject(at)) {
        if (op === 'set' || op === 'insert') at[last] = v; else if (op === 'remove') { if (!(last in at)) throw new Error(`${say}: nothing there`); delete at[last]; } else throw new Error(`"${op}" is only for lists`);
      } else throw new Error(`${say}: its parent is a text or a number`);
      if (op !== 'remove' && op !== 'move' && v === undefined) throw new Error(`${say}: value is missing`);
    }
    return out;
  }

  /** What changed between two values, one line each: {at, from, to}; a list item is named by its id. */
  function diff(a, b, at = '') {
    if (JSON.stringify(a) === JSON.stringify(b)) return [];
    const keyed = (l) => l.every((x) => isObject(x) && x.id !== undefined);
    if (Array.isArray(a) && Array.isArray(b) && keyed(a) && keyed(b)) {
      const A = new Map(a.map((x) => [String(x.id), x])), B = new Map(b.map((x) => [String(x.id), x])), out = [];
      for (const [id, x] of A) out.push(...(B.has(id) ? diff(x, B.get(id), `${at}/${id}`) : [{ at: `${at}/${id}`, from: x, to: undefined }]));
      for (const [id, x] of B) if (!A.has(id)) out.push({ at: `${at}/${id}`, from: undefined, to: x });
      const both = (m, o) => [...m.keys()].filter((id) => o.has(id));
      if (both(A, B).join() !== both(B, A).join()) out.push({ at: at + '/', order: true, from: both(A, B), to: both(B, A) });
      return out;
    }
    if (isObject(a) && isObject(b)) return [...new Set([...Object.keys(a), ...Object.keys(b)])].flatMap((k) => diff(a[k], b[k], `${at}/${k}`));
    return [{ at, from: a, to: b }];
  }

  root.WaqarRules = { KEYS, PLACES, PAGES, PARTS, NOTICES, HOME, MORE, FEATURES, check, apply, diff, contrast, ownersTexts };
})(typeof globalThis !== 'undefined' ? globalThis : this);
