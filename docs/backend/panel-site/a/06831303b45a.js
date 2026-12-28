/* Waqar panel → app link, part 3 (D243, Dec 23): every other section the next app update reads.
   Each handler: ids (panel sections), key (app_config row), setup() once, apply(S, value) for the published
   value, build(token) → the value to publish (or undefined to leave the row). The rules are in
   docs/backend/app-config/D243-apps.md. panel-link.js calls these. */
(function () {
  var SB = 'https://oirphxkoynjmqwaloexa.supabase.co', KEY = 'sb_publishable_R-BG_tD3-9CVAU3rL2yFwQ_nak88-jo';
  var FILE = SB + '/storage/v1/object/public/panel-files/';
  // D267: parts of a published value that this panel has no field for; they go back with it.
  var D = null, H = [], keep = {};
  var TOK = { 'ما يفتح شيء': 'none', 'القرآن': 'quran', 'الأذكار': 'adhkar', 'القبلة': 'qibla', 'بطاقات للمشاركة': 'share_cards', 'رمضان': 'ramadan', 'العمرة': 'umrah', 'مواقيت الصلاة': 'prayer_times', 'بطاقات المحفظة': 'wallet_cards', 'التقويم الهجري': 'calendar' };
  var LINK = 'رابط برا التطبيق', KEEP = 'مكان ثاني داخل التطبيق', INSIDE = /^(page:[a-z0-9-]{1,40}|waqar:\/\/[a-z0-9\/]{1,80}|widgets|location|names|notifications|adhan_sound)$/i, OPTS = Object.keys(TOK).concat([LINK, KEEP]);
  var OK_URL = /^https:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?([\/?#]\S*)?$/;
  function clone(x) { return JSON.parse(JSON.stringify(x)); }
  function sec(id) { return SEC.find(function (s) { return s.id === id; }); }
  function gen(p) { return p + Date.now().toString(36) + Math.random().toString(36).slice(2, 5); }
  function both(f) { f(st); f(PUB); }
  function opens(to, url) { if (to === LINK) { url = (url || '').trim(); if (!OK_URL.test(url)) throw 'الرابط لازم يبدأ بـ https://'; return url; } if (to === KEEP) { url = (url || '').trim(); if (!INSIDE.test(url)) throw 'هالمكان ما أعرفه. اختر من القائمة، أو قلها للمساعد'; return url; } return TOK[to] || 'none'; }
  function backTo(o) { if (!o || o === 'none') return ['ما يفتح شيء', '']; if (/^https:/.test(o)) return [LINK, o]; for (var k in TOK) if (TOK[k] === o) return [k, '']; return INSIDE.test(o) ? [KEEP, o] : ['ما يفتح شيء', '']; }
  var urlField = { k: 'url', l: 'الرابط، إذا اخترت «رابط برا التطبيق»', ty: 'text' };
  function withUrl(f) { return (f || []).map(function (x) { return x.k === 'to' ? { k: 'to', l: x.l, ty: 'sel', opts: OPTS } : x; }).concat(f && f.some(function (x) { return x.k === 'to'; }) ? [urlField] : []); }

  /* pictures: anything the panel shows (an upload, or one of its own pictures) goes to panel-files once */
  var UP = {};
  function picture(tk, k) {
    if (!k) return Promise.resolve(undefined);
    if (/^img\//.test(k)) return Promise.resolve(k);
    if (UP[k]) return UP[k];
    var src = k.startsWith('data:') || k.startsWith('blob:') ? k : IMG[k];
    if (!src) return Promise.resolve(undefined);
    UP[k] = fetch(src).then(function (r) { return r.blob(); }).then(function (b) {
      return b.arrayBuffer().then(function (buf) { return crypto.subtle.digest('SHA-1', buf); }).then(function (h) {
        var hex = [].map.call(new Uint8Array(h), function (x) { return ('0' + x.toString(16)).slice(-2); }).join('').slice(0, 16);
        var ext = /png/.test(b.type) ? 'png' : /webp/.test(b.type) ? 'webp' : 'jpg', path = 'img/' + hex + '.' + ext;
        // A failed upload is not remembered, so the same picture can be tried again (D267).
        return fetch(SB + '/storage/v1/object/panel-files/' + path, { method: 'POST', headers: { apikey: KEY, Authorization: 'Bearer ' + tk, 'Content-Type': b.type || 'image/jpeg', 'x-upsert': 'true' }, body: b })
          .then(function (r) { if (r.status === 401 || r.status === 403) throw 'owner'; if (!r.ok) throw 'ما ارتفعت الصورة، جرّب مرة ثانية'; IMG[path] = FILE + path; return path; });
      });
    });
    UP[k].catch(function () { delete UP[k]; });
    return UP[k];
  }
  function seen(path) { if (path && !IMG[path]) IMG[path] = FILE + path; return path; }

  /* ---------- A. Home ---------- */
  var HK = { times: 'prayer_times', ram: 'ramadan', quick: 'shortcuts', title: 'title', fri: 'friday', read: 'reading', prog: 'progress', verse: 'verse' };
  var HR = {}; for (var k in HK) HR[HK[k]] = k;
  H.push({ ids: ['home'], key: 'home_sections',
    setup: function () { var s = sec('home'); s.ed = withUrl(s.ed); s.add.f = withUrl(s.add.f); s.d = 'الترتيب والإخفاء وبطاقات جديدة. الأربع اللي تحت «يومك» توصل الحين، والباقي من النسخة الجاية'; },
    apply: function (S, v) {
      if (!Array.isArray(v)) return;
      var old = S.home.items, byK = {}, out = [], used = {};
      old.forEach(function (x) { if (x.k) byK[x.k] = x; });
      v.forEach(function (x) {
        if (!x || typeof x.id !== 'string') return;
        var k = HR[x.id];
        if (k && byK[k] && !used[k]) { used[k] = 1; byK[k].on = x.hidden === true ? 0 : 1; if (x.items) byK[k].keep = x.items; out.push(byK[k]); }
        else if (/^card-/.test(x.id)) { var b = backTo(x.opens); out.push({ t: x.title || '', s: x.body || '', on: x.hidden === true ? 0 : 1, cid: x.id, img: seen(x.image), to: b[0], url: b[1] }); }
      });
      old.forEach(function (x) { if (x.k && !used[x.k]) out.push(x); });
      S.home.items = out;
    },
    build: function (tk) {
      return Promise.all(st.home.items.map(function (x) {
        if (x.k) { var own = HK[x.k] ? { id: HK[x.k], hidden: !x.on } : null; if (own && x.keep) own.items = x.keep; return Promise.resolve(own); }
        if (!(x.t || x.s)) throw 'البطاقة الجديدة تحتاج عنوان أو كلام';
        x.cid = x.cid || gen('card-');
        var o = opens(x.to, x.url);
        return picture(tk, x.img).then(function (p) { var c = { id: x.cid, title: (x.t || '').slice(0, 60), body: (x.s || '').slice(0, 400), opens: o }; if (p) c.image = p; if (!x.on) c.hidden = true; return c; });
      })).then(function (a) { return a.filter(Boolean); });
    } });

  /* ---------- A. switches ---------- */
  var FLAGS = [['بطاقة رمضان في الرئيسية', 'توصل الحين', 'ramadan_home_card'], ['زر «مشاركة» في آية اليوم', 'توصل الحين', 'verse_share'],
    ['سطر «بطاقات للمشاركة» في المزيد', 'توصل الحين', 'more_share_cards'], ['العمرة', 'صف العمرة في المزيد', 'umrah'], ['رمضان', 'صف رمضان وبطاقته', 'ramadan'],
    ['بطاقات للمشاركة', 'كل الطرق لصفحة المشاركة', 'share_cards'], ['بطاقات المحفظة', 'صف المحفظة في المزيد', 'wallet_cards'],
    ['مشاركة الذكر برسالة', 'زر الإرسال في الأذكار', 'dhikr_share'], ['الملاحظات', 'بطاقة «شاركنا رأيك»', 'feedback'], ['التلاوات', 'جهة الاستماع في القرآن', 'recitations']];
  H.push({ ids: [], key: null,
    setup: function () {
      var f = sec('flag'); f.d = 'أول ثلاث توصل الحين، والباقي من النسخة الجاية';
      f.items = FLAGS.map(function (x) { return { t: x[0], s: x[1], on: 1, fk: x[2], id: x[0] }; });
      // The panel's own pictures look this one up by name; it follows «ويدجت من عندك».
      f.items.push({ t: 'ويدجت «من وقار»', s: 'يتغير من قسم «ويدجت من عندك»', on: 1, lk: 1, id: 'ويدجت من عندك' });
      // D248, file 104 ٣: its own row `tajweed_button`, off unless switched on (no fk, so «features» skips it).
      f.items.push({ t: 'زر التجويد في المصحف', s: 'مخفي لين تشغّله. ألوان التجويد نفسها ما انضافت بعد', on: 0, tj: 1, id: 'زر التجويد' });
      both(function (S) { S.flag = { items: clone(f.items) }; });
    } });

  /* ---------- A. the tajweed button (D248) ---------- */
  function tj(S) { return S.flag && S.flag.items.find(function (x) { return x.tj; }); }
  // Goes up when «المميزات» was changed or the row is already there. Not a plain ['flag']: panel-link.js would
  // then mark the whole section «النسخة الجاية», and its first three switches reach the app now.
  H.push({ ids: { forEach: function () {}, indexOf: function (id) { return id === 'flag' ? 0 : -1; } }, key: 'tajweed_button',
    apply: function (S, v) { var x = tj(S); if (x) x.on = v === true ? 1 : 0; },
    build: function () { var x = tj(st); return x ? !!x.on : undefined; } });

  /* ---------- A. More ---------- */
  var MORE = { 'مواقيت الصلاة': 'prayer_times', 'الموقع': 'location', 'التنبيهات': 'notifications', 'صوت الأذان': 'adhan_sound', 'رمضان': 'ramadan', 'العمرة': 'umrah', 'بطاقات للمشاركة': 'share_cards', 'بطاقات المحفظة': 'wallet_cards', 'المظهر': 'appearance', 'الحقوق والتراخيص': 'licenses' };
  H.push({ ids: ['more', 'pages'], key: 'more_rows',
    setup: function () {
      var s = sec('more'); s.add.f = withUrl(s.add.f);
      var tag = function (x) { if (MORE[x.t]) { x.mid = MORE[x.t]; x.t0 = x.t; x.s0 = x.s || ''; } };
      s.items.forEach(tag); both(function (S) { S.more.items.forEach(tag); });
    },
    apply: function (S, v) {
      if (!Array.isArray(v)) return;
      var by = {}, out = [], used = {};
      S.more.items.forEach(function (x) { if (x.mid) by[x.mid] = x; });
      v.forEach(function (x) {
        if (!x || typeof x.id !== 'string') return;
        if (by[x.id] && !used[x.id]) { used[x.id] = 1; var y = by[x.id]; if (x.title) y.t = x.title; if (x.subtitle != null) y.s = x.subtitle; if (!y.lk) y.on = x.hidden === true ? 0 : 1; out.push(y); }
        else if (/^link-/.test(x.id) && !/^link-page-/.test(x.id)) { var b = backTo(x.opens); out.push({ t: x.title || '', s: x.subtitle || '', on: x.hidden === true ? 0 : 1, lid: x.id, to: b[0], url: b[1] }); }
      });
      S.more.items.forEach(function (x) { if (x.mid && !used[x.mid]) out.push(x); });
      S.more.items = out;
    },
    build: function () {
      var out = st.more.items.map(function (x) {
        if (x.mid) { var o = { id: x.mid }; if (x.t !== x.t0) o.title = String(x.t || '').slice(0, 60); if ((x.s || '') !== x.s0) o.subtitle = String(x.s || '').slice(0, 80); if (!x.on && !x.lk) o.hidden = true; return o; }
        if (!x.t) throw 'الصف الجديد في «المزيد» يحتاج اسم';
        x.lid = x.lid || gen('link-');
        var n = { id: x.lid, title: String(x.t).slice(0, 60), opens: opens(x.to, x.url) }; if (x.s) n.subtitle = String(x.s).slice(0, 80); if (!x.on) n.hidden = true; return n;
      });
      st.pages.items.forEach(function (p) { if (p.on && p.pid) out.push({ id: 'link-page-' + p.pid.replace(/^p-/, ''), title: String(p.t || '').slice(0, 60), opens: 'page:' + p.pid }); });
      return out;
    } });

  /* ---------- A. pages ---------- */
  H.push({ ids: ['pages'], key: 'pages',
    apply: function (S, v) {
      if (!Array.isArray(v)) return;
      S.pages.items = v.filter(function (p) { return p && p.id && Array.isArray(p.blocks); }).map(function (p) {
        var bl = p.blocks.map(function (b) {
          return b.h != null ? ['h', b.h] : b.p != null ? ['p', b.p] : b.image ? ['i', seen(b.image)] : b.button != null ? ['b', b.button] : null; }).filter(Boolean);
        // D267: verses, adhkar and where a button goes have no field here; they are kept beside, and go back when publishing.
        return { t: p.title || '', s: '', on: p.hidden === true ? 0 : 1, pid: p.id, bl: bl, raw: p.blocks };
      });
    },
    build: function (tk) {
      return Promise.all(st.pages.items.map(function (p) {
        p.pid = p.pid || gen('p-');
        return Promise.all((p.bl || []).slice(0, 30).map(function (b) {
          var k = b[0], x = b[1];
          if (k === 'h') return { h: String(x || '').slice(0, 120) };
          if (k === 'p') return { p: String(x || '').slice(0, 1200) };
          if (k === 'b') { var was = (p.raw || []).find(function (r) { return r && r.button === x; }); return { button: String(x || '').slice(0, 60), opens: (was && was.opens) || 'none' }; }
          if (k === 'i') return picture(tk, x).then(function (path) { return path ? { image: path } : null; });
          return null;
        })).then(function (bl) { var blocks = bl.filter(Boolean); (p.raw || []).forEach(function (r, i) { if (r && (r.verse || r.dhikr)) blocks.splice(Math.min(i, blocks.length), 0, r); }); var o = { id: p.pid, title: String(p.t || '').slice(0, 60), blocks: blocks.slice(0, 30) }; if (!p.on) o.hidden = true; return o; });
      }));
    } });

  /* ---------- A. wallet list ---------- */
  var WAL = ['kursi', 'morning', 'evening', 'travel', 'sleep', 'home', 'qadr'];
  H.push({ ids: ['wal'], key: 'wallet_cards',
    setup: function () { var s = sec('wal'); s.note = 'يتغير في قائمة التطبيق. البطاقة نفسها في المحفظة تتغير إذا وقّعناها من جديد'; delete s.add;
      var tag = function (I) { I.forEach(function (x, i) { x.wid = WAL[i]; x.w0 = [x.t, x.s, x.col]; }); }; tag(s.items); both(function (S) { tag(S.wal.items); }); },
    apply: function (S, v) {
      if (!Array.isArray(v)) return;
      var by = {}, out = [], used = {}; S.wal.items.forEach(function (x) { by[x.wid] = x; });
      v.forEach(function (x) { var y = x && by[x.id]; if (!y || used[x.id]) return; used[x.id] = 1; if (x.name) y.t = x.name; if (x.when) y.s = x.when; if (/^#[0-9A-Fa-f]{6}$/.test(x.color || '')) y.col = x.color; y.on = x.hidden === true ? 0 : 1; out.push(y); });
      S.wal.items.forEach(function (x) { if (!used[x.wid]) out.push(x); }); S.wal.items = out;
    },
    build: function () { return st.wal.items.filter(function (x) { return x.wid; }).map(function (x) {
      var o = { id: x.wid }; if (x.t !== x.w0[0]) o.name = String(x.t).slice(0, 40); if (x.s !== x.w0[1]) o.when = String(x.s).slice(0, 80); if (x.col !== x.w0[2]) o.color = x.col; if (!x.on) o.hidden = true; return o; }); } });

  /* ---------- B. adhkar and its sections ---------- */
  function preview(t) { t = String(t || '').replace(/\s+/g, ' ').trim(); return t.length > 90 ? t.slice(0, 88) + '…' : t; }
  H.push({ ids: ['adhk', 'adsec'], key: 'adhkar', data: true,
    setup: function () {
      var names = {}; D.sections.forEach(function (x) { names[x[0]] = x[1]; });
      var s = sec('adhk'); s.d = 'كل الأذكار بأقسامها: النص والعدد والمصدر والترتيب، وتضيف ذكر'; s.sub = '';
      s.ed = [{ k: 't', l: 'النص', ty: 'area' }, { k: 'c', l: 'كم مرة', ty: 'step', min: 1, max: 100, u: '' }, { k: 'src', l: 'المصدر', ty: 'text' }];
      s.add.f = [{ k: 'sec', l: 'القسم', ty: 'sel', opts: D.sections.map(function (x) { return x[1]; }) }, { k: 't', l: 'النص', ty: 'area' }, { k: 'c', l: 'كم مرة', ty: 'step', min: 1, max: 100, u: '' }, { k: 'src', l: 'المصدر، لازم تكتبه', ty: 'text' }];
      s.items = D.adhkar.map(function (e) { return { t: e.q ? preview(e.t) : e.t, s: names[e.sec] + (e.q ? ' · فيه قرآن، نصه ما يتغير' : ''), on: 1, c: e.c, src: e.src, eid: e.id, sec: e.sec, q: e.q ? 1 : 0, o: [e.q ? preview(e.t) : e.t, e.c, e.src] }; });
      var a = sec('adsec'); a.items = D.sections.map(function (x) { return { t: x[1], s: '', on: 1, sid: x[0], t0: x[1] }; });
      both(function (S) { S.adhk = { items: clone(s.items) }; S.adsec = { items: clone(a.items) }; });
    },
    apply: function (S, v) {
      if (!v || typeof v !== 'object') return;
      var names = {}; D.sections.forEach(function (x) { names[x[0]] = x[1]; });
      if (Array.isArray(v.sections)) {
        var by = {}, out = [], used = {}; S.adsec.items.forEach(function (x) { by[x.sid] = x; });
        v.sections.forEach(function (x) { var y = x && by[x.id]; if (!y || used[x.id]) return; used[x.id] = 1; if (x.title) y.t = x.title; y.on = x.hidden === true ? 0 : 1; out.push(y); });
        S.adsec.items.forEach(function (x) { if (!used[x.sid]) out.push(x); }); S.adsec.items = out;
      }
      var ent = v.entries || {}, byE = {};
      S.adhk.items.forEach(function (x) { byE[x.eid] = x; var c = ent[x.eid]; if (!c) return;
        if (c.count >= 1 && c.count <= 100) x.c = c.count; if (c.hidden === true) x.on = 0; if (c.text && !x.q) x.t = c.text; if (c.source) x.src = c.source; });
      (Array.isArray(v.added) ? v.added : []).forEach(function (a) { if (a && a.id && names[a.section]) { var y = { t: a.text || '', s: names[a.section], on: 1, c: a.count || 1, src: a.source || '', eid: a.id, sec: a.section, added: 1 }; byE[a.id] = y; S.adhk.items.push(y); } });
      if (v.order && typeof v.order === 'object') {
        var rank = {}; Object.keys(v.order).forEach(function (sid) { (v.order[sid] || []).forEach(function (id, i) { rank[id] = i; }); });
        var secRank = {}; D.sections.forEach(function (x, i) { secRank[x[0]] = i; });
        S.adhk.items = S.adhk.items.map(function (x, i) { return [x, i]; }).sort(function (a, b) {
          var A = a[0], B = b[0]; if (A.sec !== B.sec) return secRank[A.sec] - secRank[B.sec];
          var ra = A.eid in rank ? rank[A.eid] : 1e6 + a[1], rb = B.eid in rank ? rank[B.eid] : 1e6 + b[1]; return ra - rb; }).map(function (p) { return p[0]; });
      }
    },
    build: function () {
      var names = {}; D.sections.forEach(function (x) { names[x[1]] = x[0]; });
      var entries = {}, order = {}, added = [];
      st.adhk.items.forEach(function (x) {
        if (!x.eid || x.added) {
          var sid = x.sec && D.sections.some(function (s) { return s[0] === x.sec; }) ? x.sec : names[x.sec] || 'morning';
          if (!String(x.t || '').trim()) throw 'الذكر الجديد يحتاج نص';
          if (!String(x.src || '').trim()) throw 'الذكر الجديد يحتاج المصدر';
          x.eid = x.eid || gen('x-'); x.sec = sid; x.added = 1;
          added.push({ id: x.eid, section: sid, text: String(x.t).slice(0, 1500), count: Math.max(1, Math.min(100, +x.c || 1)), source: String(x.src).slice(0, 120) });
        } else {
          var c = {}; if (+x.c !== x.o[1]) c.count = Math.max(1, Math.min(100, +x.c || 1)); if (!x.on) c.hidden = true;
          if (!x.q && x.t !== x.o[0]) c.text = String(x.t).slice(0, 1500); if (x.src !== x.o[2]) c.source = String(x.src || '').slice(0, 120);
          if (Object.keys(c).length) entries[x.eid] = c;
        }
        (order[x.sec] = order[x.sec] || []).push(x.eid);
      });
      var sections = st.adsec.items.map(function (x) { var o = { id: x.sid }; if (x.t !== x.t0) o.title = String(x.t).slice(0, 40); if (!x.on) o.hidden = true; return o; });
      return { sections: sections, entries: entries, order: order, added: added };
    } });

  /* ---------- B. share texts ---------- */
  function refName(r) { var p = r.split(':'), s = SUR[+p[0] - 1]; return s ? 'سورة ' + s[0] + ' · الآية ' + p[1] : r; }
  function entryText(id) { var e = D.adhkar.find(function (x) { return x.id === id; }); return e ? preview(e.t) : id; }
  var KIND = { dua: 'دعاء', dhikr: 'ذكر', friday: 'الجمعة' };
  H.push({ ids: ['sht'], key: 'share_texts', data: true,
    setup: function () {
      var s = sec('sht'); s.d = 'الأدعية والأذكار وآيات الجمعة: ترتيبها وإخفاؤها، وتضيف ذكر من الأذكار';
      var all = []; ['dua', 'dhikr', 'friday'].forEach(function (k) { D.share[k].forEach(function (r) { all.push({ t: /:/.test(r) ? refName(r) : entryText(r), s: KIND[k], on: 1, ref: r, kind: k }); }); });
      s.items = all; s.ed = []; s.add = { n: 'ذكر من الأذكار', f: [{ k: 't', l: 'اختر من أذكار التطبيق', ty: 'sel', opts: D.adhkar.filter(function (e) { return !e.q; }).map(function (e) { return preview(e.t); }) }] };
      both(function (S) { S.sht = { items: clone(all) }; });
    },
    apply: function (S, v) {
      if (!v || typeof v !== 'object') return;
      var out = [];
      ['dua', 'dhikr', 'friday'].forEach(function (k) {
        var list = Array.isArray(v[k]) && v[k].length ? v[k] : D.share[k], on = {}; list.forEach(function (r) { on[r] = 1; });
        list.forEach(function (r) { out.push({ t: /:/.test(r) ? refName(r) : entryText(r), s: KIND[k], on: 1, ref: r, kind: k }); });
        D.share[k].forEach(function (r) { if (!on[r]) out.push({ t: /:/.test(r) ? refName(r) : entryText(r), s: KIND[k], on: 0, ref: r, kind: k }); });
      });
      S.sht.items = out;
    },
    build: function () {
      var v = { dua: [], dhikr: [], friday: [] };
      st.sht.items.forEach(function (x) {
        if (!x.ref) { var e = D.adhkar.find(function (y) { return preview(y.t) === x.t; }); if (!e) return; x.ref = e.id; x.kind = 'dhikr'; x.s = KIND.dhikr; }
        if (x.on) v[x.kind || 'dhikr'].push(x.ref);
      });
      ['dua', 'dhikr', 'friday'].forEach(function (k) { if (!v[k].length) throw 'خل نص واحد على الأقل ظاهر في «' + KIND[k] + '»'; });
      return v;
    } });

  /* ---------- B. daily verse ---------- */
  function toRef(x) { var n = SUR.findIndex(function (s) { return 'سورة ' + s[0] === x.t || s[0] === x.t; }), a = parseInt(String(x.s || '').replace(/[^0-9]/g, ''), 10); return n >= 0 && a >= 1 && a <= SUR[n][1] ? (n + 1) + ':' + a : null; }
  H.push({ ids: ['daily'], key: 'daily', data: true,
    setup: function () { sec('daily').d = 'الآيات اللي تطلع في «آية اليوم» بالترتيب، والنص يجي من المصحف'; },
    apply: function (S, v) { keep.daily = v; if (!v || !Array.isArray(v.verses) || !v.verses.length) return; S.daily.items = v.verses.map(function (r) { var p = r.split(':'), s = SUR[+p[0] - 1]; return { t: 'سورة ' + (s ? s[0] : p[0]), s: 'الآية ' + p[1], on: 1 }; }); },
    build: function () { var verses = st.daily.items.filter(function (x) { return x.on; }).map(toRef).filter(Boolean); if (!verses.length) throw 'خل آية وحدة على الأقل في «آية اليوم»'; var day = { verses: verses }; if (keep.daily && keep.daily.duas) day.duas = keep.daily.duas; return day; } });

  /* ---------- B. occasions ---------- */
  var MONTHS = ['محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة', 'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة'];
  var OCC = ['hijri_new_year', 'ashura', 'ramadan_start', 'eid_al_fitr', 'arafah', 'eid_al_adha'];
  function md(s) { s = String(s || '').trim(); var d = parseInt(s.replace(/[٠-٩]/g, function (c) { return '٠١٢٣٤٥٦٧٨٩'.indexOf(c); }), 10), m = -1;
    MONTHS.forEach(function (n, i) { if (s.indexOf(n) >= 0 && (m < 0 || n.length > MONTHS[m].length)) m = i; }); return d >= 1 && d <= 30 && m >= 0 ? [m + 1, d] : null; }
  H.push({ ids: ['occ'], key: 'occasions',
    setup: function () { var s = sec('occ'); s.d = 'تطلع في التقويم الهجري. اكتب التاريخ مثل «27 رجب»';
      var tag = function (I) { I.forEach(function (x, i) { x.oid = OCC[i]; x.o0 = [x.t, x.s]; }); }; tag(s.items); both(function (S) { tag(S.occ.items); }); },
    apply: function (S, v) {
      if (!Array.isArray(v)) return; var by = {}; S.occ.items.forEach(function (x) { by[x.oid] = x; });
      v.forEach(function (x) { if (!x || !x.id) return; var y = by[x.id], s = x.day + ' ' + (MONTHS[x.month - 1] || '');
        if (y) { if (x.title) y.t = x.title; if (x.month) y.s = s; y.on = x.hidden === true ? 0 : 1; }
        else if (/^o-/.test(x.id)) S.occ.items.push({ t: x.title || '', s: s, on: x.hidden === true ? 0 : 1, oid: x.id }); });
    },
    build: function () { return st.occ.items.map(function (x) {
      var d = md(x.s); if (!d) throw '«' + x.t + '»: اكتب التاريخ مثل «27 رجب»';
      if (!x.oid || !x.o0) { x.oid = x.oid || gen('o-'); var n = { id: x.oid, title: String(x.t || '').slice(0, 60), month: d[0], day: d[1] }; if (!x.on) n.hidden = true; return n; }
      var o = { id: x.oid }; if (x.t !== x.o0[0]) o.title = String(x.t).slice(0, 60); if (x.s !== x.o0[1]) { o.month = d[0]; o.day = d[1]; } if (!x.on) o.hidden = true; return o; }); } });

  /* ---------- B. reciters ---------- */
  var REC_OK = /^https:\/\/([A-Za-z0-9-]+\.)*mp3quran\.net\/[^?#\s]*\/$/;
  H.push({ ids: ['rec'], key: 'reciters',
    setup: function () { var s = sec('rec'); s.add.f = s.add.f.map(function (f) { return f.k === 'url' ? { k: 'url', l: 'رابط مجلد السور من mp3quran، ينتهي بـ /', ty: 'text' } : f; });
      var tag = function (I) { I.forEach(function (x) { x.rid = String(x.img || '').replace(/^r_/, ''); x.r0 = [x.t, x.img]; }); }; tag(s.items); both(function (S) { tag(S.rec.items); }); },
    apply: function (S, v) {
      if (!Array.isArray(v)) return; var by = {}, out = [], used = {}; S.rec.items.forEach(function (x) { by[x.rid] = x; });
      v.forEach(function (x) { if (!x || !x.id || used[x.id]) return; used[x.id] = 1; var y = by[x.id];
        if (y) { if (x.name) y.t = x.name; if (x.image) y.img = seen(x.image); y.on = x.hidden === true ? 0 : 1; out.push(y); }
        else if (/^r-/.test(x.id) && x.base) out.push({ t: x.name || '', s: '114 سورة', on: x.hidden === true ? 0 : 1, rid: x.id, url: x.base, img: seen(x.image) }); });
      S.rec.items.forEach(function (x) { if (x.r0 && !used[x.rid]) out.push(x); }); S.rec.items = out;
    },
    build: function (tk) {
      if (!st.rec.items.some(function (x) { return x.on; })) throw 'خل قارئ واحد على الأقل ظاهر';
      return Promise.all(st.rec.items.map(function (x) {
        var fresh = !x.r0;
        if (fresh) { x.rid = x.rid || gen('r-'); if (!REC_OK.test(String(x.url || '').trim())) throw '«' + (x.t || 'القارئ') + '»: الرابط لازم يكون من mp3quran.net وينتهي بـ /'; }
        var changedPic = fresh ? !!x.img : x.img !== x.r0[1];
        return (changedPic ? picture(tk, x.img) : Promise.resolve(undefined)).then(function (p) {
          var o = { id: x.rid }; if (fresh || x.t !== x.r0[0]) o.name = String(x.t || '').slice(0, 40); if (fresh) o.base = String(x.url).trim(); if (p) o.image = p; if (!x.on) o.hidden = true; return o; });
      }));
    } });

  /* ---------- B. languages ---------- */
  var LFILES = {};
  document.addEventListener('change', function (e) { var t = e.target, f = t.files && t.files[0]; if (f && OPEN === 'lang') LFILES[f.name] = f; }, true);
  H.push({ ids: ['lang'], key: 'languages',
    setup: function () { var s = sec('lang'); s.d = 'ترفع ملف كلمات للغة جديدة (مثل ملف الإنجليزي)، ويطلع في اختيار اللغة';
      s.add.f = [{ k: 't', l: 'اسم اللغة بلغتها', ty: 'text' }, { k: 'code', l: 'رمزها، مثل fr أو ur', ty: 'text' }, { k: 'dir', l: 'الاتجاه', ty: 'sel', opts: ['من اليسار', 'من اليمين'] }, { k: 'file', l: 'ملف الكلمات (json)', ty: 'file' }];
      var tag = function (I) { I.forEach(function (x) { x.base = 1; }); }; tag(s.items); both(function (S) { tag(S.lang.items); }); },
    apply: function (S, v) { if (!Array.isArray(v)) return; v.forEach(function (x) { if (x && x.code && x.file) S.lang.items.push({ t: x.name || x.code, s: x.code, on: 1, code: x.code, dir: x.rtl ? 'من اليمين' : 'من اليسار', path: x.file }); }); },
    build: function (tk) {
      return Promise.all(st.lang.items.filter(function (x) { return !x.base; }).map(function (x) {
        var code = String(x.code || x.s || '').trim().toLowerCase();
        if (!/^[a-z]{2,3}$/.test(code) || code === 'ar' || code === 'en') throw 'رمز اللغة حرفين أو ثلاثة بالإنجليزي، غير ar و en';
        var done = function (path) { return x.on ? { code: code, name: String(x.t || code).slice(0, 30), rtl: x.dir === 'من اليمين', file: path } : null; };
        if (x.path) return Promise.resolve(done(x.path));
        var f = LFILES[x.file]; if (!f) throw 'ملف «' + (x.t || code) + '» ما عاد موجود هنا. احذفها وأضفها مرة ثانية';
        return f.text().then(function (txt) { var j; try { j = JSON.parse(txt); } catch (e) { throw 'ملف اللغة مو json صحيح'; } if (!j || typeof j !== 'object' || Array.isArray(j)) throw 'ملف اللغة لازم يكون {"الكلمة بالعربي": "ترجمتها"}';
          var path = 'lang/' + code + '-' + Date.now().toString(36) + '.json';
          return fetch(SB + '/storage/v1/object/panel-files/' + path, { method: 'POST', headers: { apikey: KEY, Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json', 'x-upsert': 'true' }, body: JSON.stringify(j) })
            .then(function (r) { if (!r.ok) throw r.status === 401 || r.status === 403 ? 'owner' : 'ما ارتفع ملف اللغة'; x.path = path; x.code = code; return done(path); }); });
      })).then(function (a) { return a.filter(Boolean); });
    } });

  /* ---------- C. reminders ---------- */
  var KINDS = ['adhan', 'before_prayer', 'iqama', 'after_prayer', 'morning_adhkar', 'evening_adhkar', 'daily_quran', 'last_third', 'friday', 'iftar'];
  function slots(x) { return (String(x || '').match(/\{\}/g) || []).length; }
  H.push({ ids: ['rem'], key: 'reminders',
    setup: function () { var s = sec('rem'); s.d = 'كلام كل تنبيه ووقته الأساسي، وتضيف تذكير جديد بوقته وأيامه';
      var tag = function (I) { I.forEach(function (x, i) { x.kind = KINDS[i]; x.r0 = [x.t, x.s, x.m, x.at]; }); }; tag(s.items); both(function (S) { tag(S.rem.items); }); },
    apply: function (S, v) { if (!v || typeof v !== 'object') return; S.rem.items.forEach(function (x) { var c = x.kind && v[x.kind]; if (!c) return; if (c.title) x.t = c.title; if (c.body) x.s = c.body; if (c.minutes != null && x.m != null) x.m = c.minutes; if (c.time && x.at) x.at = c.time; }); },
    build: function () { var v = {}; st.rem.items.forEach(function (x) { if (!x.kind) return; var c = {}, o = x.r0;
      if (x.t !== o[0]) { if (slots(x.t) !== slots(o[0])) throw '«' + o[0] + '»: خل علامات {} مثل ما هي'; c.title = String(x.t).slice(0, 60); }
      if (x.s !== o[1]) { if (slots(x.s) !== slots(o[1])) throw '«' + o[0] + '»: خل علامات {} مثل ما هي'; c.body = String(x.s).slice(0, 200); }
      if (x.m != null && x.m !== o[2]) c.minutes = Math.max(0, Math.min(120, +x.m || 0)); if (x.at && x.at !== o[3]) c.time = x.at;
      if (Object.keys(c).length) v[x.kind] = c; }); return v; } });
  H.push({ ids: ['rem'], key: 'custom_reminders',
    apply: function (S, v) { if (!Array.isArray(v)) return; v.forEach(function (x) { if (x && /^c-/.test(x.id)) S.rem.items.push({ t: x.title || '', s: x.body || '', on: x.active === false ? 0 : 1, cid: x.id, date: x.date, at: x.time || '20:00', dy: [0, 1, 2, 3, 4, 5, 6].filter(function (d) { return x.days && x.days.length && x.days.indexOf(d) < 0; }) }); }); },
    build: function () { var out = st.rem.items.filter(function (x) { return !x.kind; }).map(function (x) {
      if (!x.t) throw 'التذكير الجديد يحتاج عنوان'; x.cid = x.cid || gen('c-'); var off = x.dy || [];
      var days = [0, 1, 2, 3, 4, 5, 6].filter(function (d) { return off.indexOf(d) < 0; });
      if (!days.length) throw '«' + x.t + '»: اختر يوم واحد على الأقل';
      var one = { id: x.cid, title: String(x.t).slice(0, 60), body: String(x.s || '').slice(0, 200), time: x.at || '20:00', days: days.length === 7 ? [] : days, active: !!x.on }; if (x.date) one.date = x.date; return one; });
      if (out.length > 10) throw 'الحد 10 تذكيرات جديدة'; return out; } });

  /* ---------- C. prayer offsets (locked) ---------- */
  var PR = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
  H.push({ ids: ['pray'], key: 'prayer_offsets',
    apply: function (S, v) { if (!v || typeof v !== 'object') return; PR.forEach(function (p, i) { var n = v[p]; if (Number.isInteger(n) && n >= -3 && n <= 3) S.pray.v['p' + i] = n; }); },
    build: function () { var v = {}; PR.forEach(function (p, i) { v[p] = Math.max(-3, Math.min(3, Math.round(+st.pray.v['p' + i] || 0))); }); return v; } });

  /* ---------- C. Umrah points (locked) ---------- */
  var UM = [['black_stone', 'الحجر الأسود', 21.4224985, 39.8262546], ['green_light', 'الضوء الأخضر (خط البداية)', 21.4222904, 39.8268401], ['safa', 'الصفا', 21.4217996, 39.8274307], ['marwa', 'المروة', 21.4251754, 39.8271276]];
  function meters(a, b, c, d) { var R = 6371000, r = Math.PI / 180, x = (d - b) * r * Math.cos((a + c) / 2 * r), y = (c - a) * r; return Math.sqrt(x * x + y * y) * R; }
  H.push({ ids: ['umr'], key: 'umrah_points',
    setup: function () { var s = sec('umr'); s.d = 'تصحيح النقاط بحد 5 أمتار عن مكانها';
      s.f = []; UM.forEach(function (p) { s.f.push({ k: p[0] + '_lat', l: p[1] + ' · خط العرض', ty: 'text' }, { k: p[0] + '_lon', l: p[1] + ' · خط الطول', ty: 'text' }); });
      // h, s, m stay 0: the panel's Umrah picture draws from them.
      var v = { h: 0, s: 0, m: 0 }; UM.forEach(function (p) { v[p[0] + '_lat'] = String(p[2]); v[p[0] + '_lon'] = String(p[3]); }); s.v = v; both(function (S) { S.umr = { v: clone(v) }; }); },
    apply: function (S, v) { if (!v || typeof v !== 'object') return; UM.forEach(function (p) { var q = v[p[0]]; if (q && isFinite(q.lat) && isFinite(q.lon)) { S.umr.v[p[0] + '_lat'] = String(q.lat); S.umr.v[p[0] + '_lon'] = String(q.lon); } }); },
    build: function () { var v = {}; UM.forEach(function (p) { var a = parseFloat(st.umr.v[p[0] + '_lat']), b = parseFloat(st.umr.v[p[0] + '_lon']);
      if (!isFinite(a) || !isFinite(b)) throw p[1] + ': اكتب أرقام صحيحة'; if (meters(p[2], p[3], a, b) > 5) throw p[1] + ': أبعد من 5 أمتار عن مكانه'; v[p[0]] = { lat: a, lon: b }; }); return v; } });

  /* ---------- C. cities ---------- */
  var QC = [108410, 104515, 109223, 105343, 110336, 110690, 101628, 106281];
  var ZONES = ['Asia/Riyadh', 'Asia/Dubai', 'Asia/Kuwait', 'Asia/Qatar', 'Asia/Bahrain', 'Asia/Muscat', 'Asia/Amman', 'Africa/Cairo', 'Asia/Karachi', 'Asia/Jakarta', 'Asia/Kuala_Lumpur', 'Europe/Istanbul', 'Europe/London', 'America/New_York'];
  H.push({ ids: ['city'], key: 'quick_cities',
    setup: function () { var s = sec('city'); s.d = 'المدن السريعة بالترتيب، وتضيف مدينة ناقصة بمكانها ووقتها';
      s.add.f = [{ k: 't', l: 'اسم المدينة بالعربي', ty: 'text' }, { k: 'en', l: 'اسمها بالإنجليزي', ty: 'text' }, { k: 'lat', l: 'خط العرض', ty: 'text' }, { k: 'lon', l: 'خط الطول', ty: 'text' }, { k: 'zone', l: 'التوقيت', ty: 'sel', opts: ZONES }];
      var tag = function (I) { I.forEach(function (x, i) { x.gid = QC[i]; }); }; tag(s.items); both(function (S) { tag(S.city.items); }); },
    apply: function (S, v) { if (!Array.isArray(v)) return; var by = {}, out = [], used = {}; S.city.items.forEach(function (x) { by[x.gid] = x; });
      v.forEach(function (id) { var y = by[id]; if (y && !used[id]) { used[id] = 1; y.on = 1; out.push(y); } });
      S.city.items.forEach(function (x) { if (!used[x.gid]) { if (x.gid && typeof x.gid === 'number') x.on = 0; out.push(x); } }); S.city.items = out; },
    build: function () { var out = st.city.items.filter(function (x) { return x.on; }).map(function (x) { return x.gid || (x.xid = x.xid || gen('x-')); });
      if (out.length < 2 || out.length > 16) throw 'المدن السريعة من 2 إلى 16'; return out; } });
  H.push({ ids: ['city'], key: 'extra_cities',
    apply: function (S, v) { if (!Array.isArray(v)) return; v.forEach(function (c) { if (c && c.id && !S.city.items.some(function (x) { return x.xid === c.id; })) S.city.items.push({ t: c.name_ar, en: c.name_en, lat: String(c.lat), lon: String(c.lon), zone: c.zone, on: 0, xid: c.id }); }); },
    build: function () { return st.city.items.filter(function (x) { return !x.gid; }).map(function (x) {
      var a = parseFloat(x.lat), b = parseFloat(x.lon); if (!(a >= -90 && a <= 90 && b >= -180 && b <= 180)) throw '«' + x.t + '»: خط العرض والطول غلط';
      if (!x.t || !x.en) throw '«' + (x.t || x.en || 'المدينة') + '»: اكتب الاسم بالعربي والإنجليزي';
      x.xid = x.xid || gen('x-'); return { id: x.xid, name_ar: String(x.t).slice(0, 60), name_en: String(x.en).slice(0, 60), country: 'SA', lat: a, lon: b, zone: x.zone || 'Asia/Riyadh' }; }); } });

  /* ---------- C. colours ---------- */
  function lum(h) { var c = [1, 3, 5].map(function (i) { var v = parseInt(h.substr(i, 2), 16) / 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }); return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]; }
  function contrast(a, b) { var x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); }
  H.push({ ids: ['color'], key: 'colors',
    setup: function () { sec('color').d = 'ألوان الوضع الفاتح. الداكن والزيتوني يبقون مثل ما هم'; },
    apply: function (S, v) { keep.colors = v; var l = v && v.light; if (!l) return; ['acc:accent', 'gold:gold', 'page:page', 'ink:ink'].forEach(function (p) { p = p.split(':'); if (/^#[0-9A-Fa-f]{6}$/.test(l[p[1]] || '')) S.color.v[p[0]] = l[p[1]]; }); },
    build: function () { var c = st.color.v; if (contrast(c.ink, c.page) < 4.5) throw 'لون الكتابة على الخلفية ما يبان زين، اختر ألوان أوضح'; var all = { light: { accent: c.acc, gold: c.gold, page: c.page, ink: c.ink } }; if (keep.colors && keep.colors.dark) all.dark = keep.colors.dark; return all; } });

  /* ---------- C. the panel's widget ---------- */
  var WS = { 'صورة وكلام': 'photo_text', 'كلام كبير': 'big_text', 'رقم وعنوان': 'number_title' };
  H.push({ ids: ['wid'], key: 'panel_widget',
    setup: function () { var s = sec('wid'); s.d = 'ويدجت «من وقار» الجديد يعرض اللي تكتبه هنا'; s.f = s.f.concat([{ k: 'n', l: 'الرقم (لشكل «رقم وعنوان»)', ty: 'text' }]); },
    apply: function (S, v) { keep.widget = v; if (!v || !v.style) return; for (var k in WS) if (WS[k] === v.style) S.wid.v.sh = k; S.wid.v.t = v.title || ''; S.wid.v.s = v.body || ''; if (v.number != null) S.wid.v.n = String(v.number); if (v.image) S.wid.v.img = seen(v.image); },
    build: function (tk) { var v = st.wid.v; if (!v.t && !v.s) throw 'الويدجت يحتاج عنوان أو كلام';
      return picture(tk, v.sh === 'صورة وكلام' ? v.img : null).then(function (p) { var o = { style: WS[v.sh] || 'photo_text', title: String(v.t || '').slice(0, 40), body: String(v.s || '').slice(0, 120) }; if (v.n) o.number = String(v.n).slice(0, 8); if (p) o.image = p; if (keep.widget && keep.widget.opens) o.opens = keep.widget.opens; return o; }); } });

  window.waqarKeys = {
    handlers: H,
    load: function () { return fetch('/panel-data.json', { cache: 'no-store' }).then(function (r) { return r.json(); }).then(function (d) { D = d; }); },
    sections: function () { var s = {}; H.forEach(function (h) { h.ids.forEach(function (id) { s[id] = 1; }); }); return s; }
  };
})();
