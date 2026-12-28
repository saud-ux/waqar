/* Waqar panel → app link, part 1 (Dec 23).
   «انشر» saves the sections the app already reads (D240 table app_config) to Supabase:
   home_sections (ترتيب الرئيسية), announcement (رسالة داخل التطبيق), features (المميزات), strings (كلام التطبيق).
   The sign-in is the one of the notes page (same site, same saved session). Sections the app cannot read yet
   say «يوصل مع تحديث التطبيق». Home and share photos already reach the app from «الملاحظات».
   Part 2 (D242): المؤذنين. A new recording becomes a ≤30 s mono 22050 Hz WAV here, goes to the bucket adhan-sounds,
   and the list goes in app_config «adhan_sounds». Apps from the next version read it, live while open. */
(function () {
  var SB = 'https://oirphxkoynjmqwaloexa.supabase.co', KEY = 'sb_publishable_R-BG_tD3-9CVAU3rL2yFwQ_nak88-jo';
  var STORE = 'waqar-inbox-session';
  var HK = { fri: 'friday', read: 'reading', prog: 'progress', verse: 'verse' }, ORDER = ['friday', 'reading', 'progress', 'verse'];
  var FL = [['بطاقة رمضان في الرئيسية', 'تطلع في رمضان بس، وصفحة رمضان في «المزيد» تبقى', 'ramadan_home_card'],
            ['زر «مشاركة» في آية اليوم', '«اقرأ في المصحف» يبقى', 'verse_share'],
            ['سطر «بطاقات للمشاركة» في المزيد', 'صفحة المشاركة تنفتح من الجمعة وآية اليوم', 'more_share_cards']];
  var LINK = 'رابط برا التطبيق', NONE = 'ما يفتح شيء', KEEP = 'مكان ثاني داخل التطبيق';
  var LINKED = { home: 1, inapp: 1, flag: 1, words: 1, adhan: 1 }, VIA_NOTES = { photos: 1, bg: 1 };
  var BUILT = [['first', 'الأذان الأول', '24 ثانية'], ['second', 'الأذان الثاني', '21 ثانية'], ['system', 'صوت تنبيه النظام', 'بدون أذان']];
  var FILES = {}, URLS = {}, player = null;
  var SERVER = null, ANN_ID = '', ANN_SIG = '', going = false, busy = false;

  function ready() { try { return typeof SEC !== 'undefined' && typeof st !== 'undefined' && typeof PUB !== 'undefined' && typeof say === 'function' && document.getElementById('page'); } catch (e) { return false; } }
  var tries = 0; (function wait() {
    if (ready() && window.waqarKeys) return window.waqarKeys.load().then(function () { KEYS = window.waqarKeys.handlers; }, function () { KEYS = window.waqarKeys.handlers.filter(function (h) { return !h.data; }); }).then(start);
    if (++tries < 600) setTimeout(wait, 100); })();
  var KEYS = [], BASE = null, UIDS = {};

  function clone(x) { return JSON.parse(JSON.stringify(x)); }
  function redraw() { try { if (OPEN) sheet(true); else pageR(); } catch (e) {} }

  /* ---------- the panel, told the truth ---------- */
  function start() {
    // D243: every section with a key for the next app version is linked too.
    KEYS.forEach(function (k) { k.ids.forEach(function (id) { LINKED[id] = 1; }); });
    HOW.soon = ['يوصل مع تحديث التطبيق', 'u'];
    HOW.notes = ['من «الملاحظات»', 'n'];
    SEC.forEach(function (s) {
      if (LINKED[s.id] || s.id === 'notes') return;
      if (VIA_NOTES[s.id]) { s.how = 'notes'; s.d = s.id === 'photos' ? 'تغيّرها من «الملاحظات» ← خلفيات الرئيسية، وتوصل علطول' : 'تضيفها من «الملاحظات» ← بطاقات المشاركة، وتوصل علطول'; return; }
      if (s.how === 'now' || s.how === 'live') s.how = 'soon';
    });
    // D267: these two are only drawn on this page; the same wishes reach the apps through «المساعد».
    ['look', 'fine'].forEach(function (id) { var s = SEC.find(function (x) { return x.id === id; }); if (s) s.d = 'هنا تجربة على الصورة بس. اطلبها من «المساعد» وتوصل للتطبيق علطول'; });
    var f = SEC.find(function (s) { return s.id === 'flag'; });
    f.d = 'تشغّل أو تطفي هالثلاث عن الكل، والباقي مع تحديث التطبيق';
    f.items = FL.map(function (x) { return { t: x[0], s: x[1], on: 1, fk: x[2] }; });
    st.flag = { items: clone(f.items) }; PUB.flag = { items: clone(f.items) };
    HOW.next = ['يوصل من النسخة الجاية للتطبيق', 'u'];
    var ad = SEC.find(function (s) { return s.id === 'adhan'; });
    ad.how = 'next'; ad.d = 'تضيف صوت أو ترتّب القائمة. الجوالات اللي فيها النسخة الجاية تشوفه علطول';
    ad.items.forEach(function (x, i) { if (BUILT[i]) x.sid = BUILT[i][0]; });
    st.adhan.items.forEach(function (x, i) { if (BUILT[i]) x.sid = BUILT[i][0]; });
    PUB.adhan.items.forEach(function (x, i) { if (BUILT[i]) x.sid = BUILT[i][0]; });
    var h = SEC.find(function (s) { return s.id === 'home'; });
    h.d = 'الجمعة ووقفت هنا والأذكار وآية اليوم: ترتيبها وإخفاؤها يوصل علطول';
    var m = SEC.find(function (s) { return s.id === 'inapp'; });
    m.d = 'تطلع فوق «يومك» لين يقفلها الشخص، وكل رسالة جديدة تطلع للكل من جديد';
    m.f = [{ k: 'on', l: 'ظاهرة', ty: 'check' }, { k: 'h', l: 'العنوان، 80 حرف بالكثير', ty: 'text' }, { k: 't', l: 'الكلام، 400 حرف بالكثير', ty: 'text' },
           { k: 'to', l: 'إذا ضغطها', ty: 'sel', opts: [NONE, 'القرآن', 'الأذكار', 'القبلة', 'مواقيت الصلاة', 'رمضان', 'العمرة', 'بطاقات للمشاركة', 'بطاقات المحفظة', 'التقويم الهجري', LINK, KEEP] }, { k: 'url', l: 'الرابط، يبدأ بـ https://', ty: 'text' }];
    var v = { on: 0, h: '', t: '', to: NONE, url: '' };
    st.inapp = { v: clone(v) }; PUB.inapp = { v: clone(v) };
    KEYS.forEach(function (k) { if (k.setup) try { k.setup(); } catch (e) { console.warn('waqar setup', e); } });
    KEYS.forEach(function (k) { k.ids.forEach(function (id) { var s = SEC.find(function (x) { return x.id === id; }); if (s && id !== 'home' && s.how !== 'lock') s.how = 'next'; }); });
    // D267: what every linked section is before the server's answer, so a second answer starts clean and adds nothing twice.
    BASE = {}; Object.keys(LINKED).forEach(function (id) { if (PUB[id]) BASE[id] = clone(PUB[id]); });
    redraw();
    load();
  }

  /* D267: the review compares items by their uid, which the lists made here did not have, so one change looked like a
     removal and two additions. The same thing gets the same number in the draft and in the published copy. */
  function stable(x) { return x.eid || x.sid || x.fk || x.oid || x.rid || x.lid || x.mid || x.cid || x.pid || x.wid || x.code || (x.ref && x.kind + x.ref) || x.k || (x.tj && 'tj') || (x.gid && 'g' + x.gid) || null; }
  function tag(S) {
    Object.keys(LINKED).forEach(function (id) {
      if (!S[id] || !Array.isArray(S[id].items)) return;
      S[id].items.forEach(function (x, i) { var s = stable(x), k = id + '|' + (s === null ? '#' + i + '|' + (x.t || '') + (x.s || '') : s); if (x.uid === undefined) x.uid = UIDS[k] || (UIDS[k] = uid++); else if (!UIDS[k]) UIDS[k] = x.uid; });
    });
  }

  /* ---------- what the app has now ---------- */
  var again = 0;
  function tell(ok) { try { window.waqarLink.server = ok; dispatchEvent(new CustomEvent('waqar:server', { detail: { ok: ok } })); } catch (e) {} }
  function load() {
    clearTimeout(again);
    fetch(SB + '/rest/v1/app_config?select=key,value', { headers: { apikey: KEY }, cache: 'no-store' })
      .then(function (r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
      .then(function (rows) {
        SERVER = {}; rows.forEach(function (x) { SERVER[x.key] = x.value; });
        // Sections with changes that are not published yet keep what the owner typed (a slow answer must not undo them).
        var keep = {}; LOG.forEach(function (l) { if (st[l.id]) keep[l.id] = st[l.id]; });
        Object.keys(BASE).forEach(function (id) { st[id] = clone(BASE[id]); PUB[id] = clone(BASE[id]); });
        ANN_ID = ''; ANN_SIG = '';
        apply(PUB); tag(PUB); apply(st); tag(st);
        Object.keys(keep).forEach(function (id) { st[id] = keep[id]; });
        redraw(); tell(true);
      }).catch(function () { SERVER = null; clearTimeout(again); again = setTimeout(load, 8000); tell(false); });
  }

  function apply(S) {
    var hs = SERVER.home_sections;
    if (Array.isArray(hs)) {
      var listed = [], hidden = {};
      hs.forEach(function (x) { if (x && ORDER.indexOf(x.id) >= 0 && listed.indexOf(x.id) < 0) { listed.push(x.id); if (x.hidden === true) hidden[x.id] = 1; } });
      var order = listed.concat(ORDER.filter(function (id) { return listed.indexOf(id) < 0; }));
      var items = S.home.items, slots = [], mine = [];
      items.forEach(function (x, i) { if (HK[x.k]) { slots.push(i); mine.push(x); } });
      mine.sort(function (a, b) { return order.indexOf(HK[a.k]) - order.indexOf(HK[b.k]); });
      slots.forEach(function (p, i) { items[p] = mine[i]; mine[i].on = hidden[HK[mine[i].k]] ? 0 : 1; });
    }
    var a = SERVER.announcement;
    if (a && typeof a === 'object') {
      ANN_ID = a.id || ''; ANN_SIG = sig(a.title, a.body, (a.link || '') + '|' + (a.opens || ''));
      var BACK = { quran: 'القرآن', adhkar: 'الأذكار', qibla: 'القبلة', prayer_times: 'مواقيت الصلاة', ramadan: 'رمضان', umrah: 'العمرة', share_cards: 'بطاقات للمشاركة', wallet_cards: 'بطاقات المحفظة', calendar: 'التقويم الهجري' };
      S.inapp.v = { on: a.active === true ? 1 : 0, h: a.title || '', t: a.body || '', to: a.link ? LINK : BACK[a.opens] || (a.opens && a.opens !== 'none' ? KEEP : NONE), url: a.link || (BACK[a.opens] || a.opens === 'none' ? '' : a.opens) || '' };
    }
    var fe = SERVER.features;
    if (fe && typeof fe === 'object') S.flag.items.forEach(function (x) { if (x.fk) x.on = fe[x.fk] === false ? 0 : 1; });
    var al = SERVER.adhan_sounds;
    if (Array.isArray(al)) {
      var list = [], seen = {};
      al.forEach(function (x) {
        if (!x || typeof x.id !== 'string' || seen[x.id]) return; seen[x.id] = 1;
        var b = BUILT.find(function (y) { return y[0] === x.id; });
        if (b) list.push({ t: x.name || b[1], s: b[2], on: x.hidden === true ? 0 : 1, sid: b[0], pl: b[0] !== 'system' ? 1 : undefined, lk: b[0] === 'system' ? 1 : undefined });
        else if (x.file) { URLS[x.id] = SB + '/storage/v1/object/public/adhan-sounds/' + encodeURIComponent(x.file); list.push({ t: x.name || 'مؤذن', s: Math.round(x.seconds || 0) + ' ثانية', on: x.hidden === true ? 0 : 1, sid: x.id, file: x.file, sec: x.seconds, pl: 1 }); }
      });
      BUILT.forEach(function (b) { if (!seen[b[0]]) list.push({ t: b[1], s: b[2], on: 1, sid: b[0], pl: b[0] !== 'system' ? 1 : undefined, lk: b[0] === 'system' ? 1 : undefined }); });
      S.adhan.items = list;
    }
    KEYS.forEach(function (k) { if (k.key && k.apply && SERVER[k.key] !== undefined) try { k.apply(S, SERVER[k.key]); } catch (e) { console.warn('waqar apply', k.key, e); } });
    var w = SERVER.strings;
    if (w && typeof w === 'object') {
      var ar = w.ar || {}, en = w.en || {};
      Object.keys(ar).concat(Object.keys(en)).forEach(function (k) {
        if (!(k in WORDS)) return;
        S.words.v[k] = [ar[k] || k, en[k] || WORDS[k]];
      });
    }
  }
  function ann0Go(to) { return { 'القرآن': 'quran', 'الأذكار': 'adhkar', 'القبلة': 'qibla', 'مواقيت الصلاة': 'prayer_times', 'رمضان': 'ramadan', 'العمرة': 'umrah', 'بطاقات للمشاركة': 'share_cards', 'بطاقات المحفظة': 'wallet_cards', 'التقويم الهجري': 'calendar' }[to]; }
  function sig(t, b, l) { return JSON.stringify([t || '', b || '', l || '']); }
  function slots(x) { return (String(x).match(/\{\}/g) || []).length; }

  /* ---------- what «انشر» sends ---------- */
  function rows() {
    var home = st.home.items.filter(function (x) { return HK[x.k]; }).map(function (x) { return { id: HK[x.k], hidden: !x.on }; });
    var v = st.inapp.v, title = (v.h || '').trim(), body = (v.t || '').trim(), url = v.to === LINK ? (v.url || '').trim() : '';
    if (v.on && !title && !body) throw 'الرسالة فاضية: اكتب عنوان أو كلام، أو أطفّها';
    if (title.length > 80) throw 'عنوان الرسالة أطول من 80 حرف';
    if (body.length > 400) throw 'كلام الرسالة أطول من 400 حرف';
    if (url && !/^https:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?([\/?#]\S*)?$/.test(url)) throw 'الرابط لازم يبدأ بـ https:// وبدون مسافات';
    if (v.to === LINK && !url) throw 'اكتب الرابط، أو اختر «ما يفتح شيء»';
    var place = ann0Go(v.to) || (v.to === KEEP ? v.url : '');
    var s = sig(title, body, url + '|' + (place || ''));
    if (!ANN_ID || s !== ANN_SIG) ANN_ID = 'm' + Date.now().toString(36);
    // The picture and the days are set by «المساعد»; the panel keeps them, unless the last day has passed: then this is another message.
    var had = SERVER.announcement || {}, ann = { id: ANN_ID, active: !!v.on, title: title, body: body }; if (url) ann.link = url;
    if (!(had.until && had.until < new Date().toISOString().slice(0, 10))) ['image', 'from', 'until'].forEach(function (k) { if (had[k] !== undefined) ann[k] = had[k]; });
    var GO = { 'القرآن': 'quran', 'الأذكار': 'adhkar', 'القبلة': 'qibla', 'مواقيت الصلاة': 'prayer_times', 'رمضان': 'ramadan', 'العمرة': 'umrah', 'بطاقات للمشاركة': 'share_cards', 'بطاقات المحفظة': 'wallet_cards', 'التقويم الهجري': 'calendar' };
    if (GO[v.to] || place) ann.opens = GO[v.to] || place;
    var feat = {}; st.flag.items.forEach(function (x) { if (x.fk) feat[x.fk] = !!x.on; });
    var ar = {}, en = {}, bad = [];
    Object.keys(st.words.v).forEach(function (k) {
      var x = st.words.v[k]; if (!(k in WORDS)) return;
      var a = (x[0] || '').trim(), e = (x[1] || '').trim();
      if (a && a !== k) { if (slots(a) !== slots(k) || a.length > 300) bad.push(k); else ar[k] = a; }
      if (e && e !== WORDS[k]) { if (slots(e) !== slots(k) || e.length > 300) bad.push(k); else en[k] = e; }
    });
    if (bad.length) throw '«' + bad[0] + '»: خل علامات {} مثل ما هي وبدون ما يطول عن 300 حرف';
    // Words this panel does not list (newer ones, or the English of the owner's own texts) stay as they are.
    var hw = SERVER.strings || {}; [[ar, hw.ar], [en, hw.en]].forEach(function (p) { Object.keys(p[1] || {}).forEach(function (k) { if (!(k in WORDS)) p[0][k] = p[1][k]; }); });
    // D267: only what was changed here goes up. Before, all four went up each time, over what another page or device had published.
    var of = { home_sections: 'home', announcement: 'inapp', features: 'flag', strings: 'words' }, touched = {}; LOG.forEach(function (l) { touched[l.id] = 1; });
    return [{ key: 'home_sections', value: home }, { key: 'announcement', value: ann }, { key: 'features', value: feat }, { key: 'strings', value: { ar: ar, en: en } }].filter(function (r) { return touched[of[r.key]]; });
  }

  /* ---------- المؤذنين ---------- */
  // The panel keeps only the file's name; the file itself is kept here when it is picked.
  document.addEventListener('change', function (e) {
    var f = e.target.files && e.target.files[0];
    if (f && e.target.dataset && e.target.dataset.au) FILES[f.name] = f;
  }, true);

  // Any recording → WAV, 16-bit PCM, one channel, 22050 Hz, at most 30 s, a short fade at a cut.
  function toWav(file) {
    return file.arrayBuffer().then(function (buf) {
      var AC = window.AudioContext || window.webkitAudioContext, ac = new AC();
      return new Promise(function (ok, no) { ac.decodeAudioData(buf, ok, no); }).then(function (au) {
        try { ac.close(); } catch (e) {}
        var RATE = 22050, secs = Math.min(au.duration, 30), n = Math.floor(secs * RATE);
        var off = new OfflineAudioContext(1, n, RATE), src = off.createBufferSource();
        src.buffer = au; src.connect(off.destination); src.start(0);
        return off.startRendering().then(function (r) {
          var d = r.getChannelData(0), peak = 0, i;
          for (i = 0; i < d.length; i++) peak = Math.max(peak, Math.abs(d[i]));
          var gain = peak > 0 && peak < 0.5 ? 0.9 / peak : 1, fade = au.duration > 30 ? Math.floor(0.4 * RATE) : 0;
          var out = new DataView(new ArrayBuffer(44 + d.length * 2));
          var w = function (o, s) { for (var k = 0; k < s.length; k++) out.setUint8(o + k, s.charCodeAt(k)); };
          w(0, 'RIFF'); out.setUint32(4, 36 + d.length * 2, true); w(8, 'WAVE'); w(12, 'fmt ');
          out.setUint32(16, 16, true); out.setUint16(20, 1, true); out.setUint16(22, 1, true);
          out.setUint32(24, RATE, true); out.setUint32(28, RATE * 2, true); out.setUint16(32, 2, true); out.setUint16(34, 16, true);
          w(36, 'data'); out.setUint32(40, d.length * 2, true);
          for (i = 0; i < d.length; i++) {
            var v = d[i] * gain; if (fade && i > d.length - fade) v *= (d.length - i) / fade;
            v = Math.max(-1, Math.min(1, v)); out.setInt16(44 + i * 2, v < 0 ? v * 0x8000 : v * 0x7fff, true);
          }
          return { blob: new Blob([out.buffer], { type: 'audio/wav' }), seconds: Math.round(secs * 10) / 10 };
        });
      });
    });
  }

  function upload(tk, name, blob) {
    return fetch(SB + '/storage/v1/object/adhan-sounds/' + encodeURIComponent(name), { method: 'POST',
      headers: { apikey: KEY, Authorization: 'Bearer ' + tk, 'Content-Type': 'audio/wav', 'x-upsert': 'true', 'Cache-Control': '31536000' }, body: blob })
      .then(function (r) { if (r.status === 401 || r.status === 403) throw 'owner'; if (!r.ok) throw 'upload'; });
  }

  // The list as the apps read it; new recordings are made and uploaded first.
  function sounds(tk) {
    var items = st.adhan.items, jobs = [];
    items.forEach(function (x) {
      if (x.sid) return;
      var f = FILES[x.file];
      if (!f) throw 'التسجيل «' + (x.t || '') + '» ما عاد موجود هنا. احذفه وأضفه مرة ثانية';
      jobs.push(toWav(f).then(function (w) {
        var id = 'm-' + Date.now().toString(36) + Math.random().toString(36).slice(2, 5);
        var name = id + '.wav';
        return upload(tk, name, w.blob).then(function () { x.sid = id; x.file = name; x.sec = w.seconds; x.s = Math.round(w.seconds) + ' ثانية'; URLS[id] = URL.createObjectURL(w.blob); });
      }, function (e) { if (e === 'owner') throw e; throw 'ما قدرت أقرا «' + (x.t || '') + '». جرّب ملف ثاني (mp3 أو m4a أو wav)'; }));
    });
    return Promise.all(jobs).then(function () {
      if (items.filter(function (x) { return x.sid && !BUILT.some(function (b) { return b[0] === x.sid; }); }).length > 9) throw 'الحد 12 صوت مع أصوات التطبيق';
      return items.map(function (x) {
        var b = BUILT.find(function (y) { return y[0] === x.sid; });
        var name = String(x.t || '').trim().slice(0, 40);
        if (b) { var o = { id: b[0] }; if (name && name !== b[1]) o.name = name; if (!x.on && b[0] !== 'system') o.hidden = true; return o; }
        var n = { id: x.sid, name: name || 'مؤذن', seconds: x.sec, file: x.file }; if (!x.on) n.hidden = true; return n;
      });
    });
  }

  window.waqarLink = { toWav: toWav, server: null, reload: load, linked: function (id) { return !!LINKED[id]; },
    // D267: the sections with changes not published yet, and the settings they belong to, for the pages in the other tabs.
    drafts: function () { var own = { home: 'home_sections', inapp: 'announcement', flag: 'features', words: 'strings', adhan: 'adhan_sounds' }, out = {}; LOG.forEach(function (l) { if (own[l.id]) out[own[l.id]] = 1; KEYS.forEach(function (k) { if (k.key && k.ids.indexOf(l.id) >= 0) out[k.key] = 1; }); }); return Object.keys(out); },
    signedIn: function () { try { var x = JSON.parse(localStorage.getItem(STORE) || 'null'); return !!(x && x.refresh_token); } catch (e) { return false; } } };

  // ▶ plays the real recording when the panel has it.
  addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('[data-play]');
    if (!b || typeof OPEN === 'undefined' || OPEN !== 'adhan') return;
    var li = b.closest('li'), tg = li && li.querySelector('[data-tg]'), lis = li ? [].slice.call(li.parentNode.children) : [];
    var x = st.adhan.items[tg ? +tg.dataset.tg : lis.indexOf(li)];
    var u = x && (URLS[x.sid] || (x.file && FILES[x.file] && URL.createObjectURL(FILES[x.file])));
    if (!u) return;
    e.stopImmediatePropagation();
    if (player) { player.pause(); if (player.src === u) { player = null; return; } }
    player = new Audio(u); player.play().catch(function () { say('ما اشتغل التسجيل'); });
  }, true);

  /* ---------- the owner's sign-in, shared with «الملاحظات» ---------- */
  function token() {
    var s = null; try { s = JSON.parse(localStorage.getItem(STORE) || 'null'); } catch (e) {}
    if (!s || !s.refresh_token) return Promise.reject('signin');
    if (s.access_token && s.expires_at - 60000 > Date.now()) return Promise.resolve(s.access_token);
    return fetch(SB + '/auth/v1/token?grant_type=refresh_token', { method: 'POST', headers: { apikey: KEY, 'Content-Type': 'application/json' }, body: JSON.stringify({ refresh_token: s.refresh_token }) })
      .then(function (r) { if (!r.ok) throw 'signin'; return r.json(); })
      .then(function (t) {
        var n = { access_token: t.access_token, refresh_token: t.refresh_token, email: (t.user && t.user.email) || s.email || '', expires_at: Date.now() + (t.expires_in || 3600) * 1000 };
        try { localStorage.setItem(STORE, JSON.stringify(n)); } catch (e) {}
        return n.access_token;
      });
  }

  function send(list, withSounds) {
    return token().then(function (tk) {
      return (withSounds ? sounds(tk).then(function (v) { list.push({ key: 'adhan_sounds', value: v }); }) : Promise.resolve()).then(function () {
        // A key goes up only when its section was changed here (D267): not the panel's own defaults, and not a row
        // that «المساعد», the names page or another device may have changed since.
        return Promise.all(KEYS.filter(function (k) { return k.key && k.build && LOG.some(function (l) { return k.ids.indexOf(l.id) >= 0; }); }).map(function (k) { return Promise.resolve().then(function () { return k.build(tk); }).then(function (v) { return [k.key, v]; }); }));
      }).then(function (built) {
        built.forEach(function (b) { if (b[1] === undefined) return; var i = list.findIndex(function (x) { return x.key === b[0]; }); if (i >= 0) list[i].value = b[1]; else list.push({ key: b[0], value: b[1] }); });
        return tk;
      });
    }).then(function (tk) {
      return fetch(SB + '/rest/v1/app_config?on_conflict=key', { method: 'POST',
        headers: { apikey: KEY, Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json', Prefer: 'resolution=merge-duplicates,return=representation' },
        body: JSON.stringify(list) });
    }).then(function (r) {
      if (r.status === 401 || r.status === 403) throw 'owner';
      if (!r.ok) return r.text().then(function (t) { throw 'HTTP ' + r.status + ' ' + t.slice(0, 120); });
      return r.json();
    }).then(function (saved) {
      if (!Array.isArray(saved) || saved.length < list.length) throw 'owner';
      SERVER = SERVER || {}; list.forEach(function (x) { SERVER[x.key] = x.value; }); var an = list.find(function (x) { return x.key === 'announcement'; }); if (an) ANN_SIG = sig(an.value.title, an.value.body, (an.value.link || '') + '|' + (an.value.opens || ''));
    });
  }

  addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('#pub');
    if (!b || going) return;
    e.stopImmediatePropagation(); e.preventDefault();
    if (busy) return;
    var ids = {}; LOG.forEach(function (l) { ids[l.id] = 1; });
    var mine = Object.keys(ids).filter(function (id) { return LINKED[id]; }), rest = Object.keys(ids).filter(function (id) { return !LINKED[id]; });
    var go = function (msg) { going = true; try { b.click(); } finally { going = false; } setTimeout(function () { say(msg); }, 40); };
    if (!mine.length) return go(rest.length ? 'انحفظ هنا، ويوصل للتطبيق مع تحديثه الجاي' : 'انتشر');
    if (!SERVER) { load(); return say('ما قدرت أقرا إعدادات التطبيق من النت. تأكد من النت وجرّب بعد شوي'); }
    var list; try { list = rows(); } catch (m) { return say(String(m)); }
    busy = true; var old = b.innerHTML; b.disabled = true; b.textContent = 'لحظة، ينشر…';
    var done = function () { busy = false; b.disabled = false; b.innerHTML = old; };
    var withSounds = !!ids.adhan;
    send(list, withSounds).then(function () {
      done(); go(rest.length ? 'وصل للتطبيق، إلا اللي يحتاج تحديث' : ids.adhan ? 'وصل. المؤذنين يطلعون في النسخة الجاية من التطبيق، والباقي علطول' : 'وصل، ويتغير عند الناس علطول');
    }, function (m) {
      done(); if (window.console) console.warn('waqar publish', m);
      say(typeof m === 'string' && m.length > 12 && !/^HTTP/.test(m) ? m : m === 'upload' ? 'ما ارتفع التسجيل، جرّب مرة ثانية' : m === 'signin' ? 'سجّل دخولك من «الملاحظات» فوق، بعدها انشر' : m === 'owner' ? 'الحساب هذا ما يقدر ينشر. ادخل بحسابك من «الملاحظات»' : 'ما وصل، النت أو الخادم. جرّب مرة ثانية');
    });
  }, true);
})();
