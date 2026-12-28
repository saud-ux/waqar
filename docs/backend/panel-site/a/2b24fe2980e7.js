/* «التطبيق الحين» (2026-12-28, owner: «قائمة يعرض لي التطبيق الحين والتغييرات اللي فيه، شكل آيفون واللي فيه، وأندرويد واللي فيه»).
   The iPhone in the store: Apple's own page of the app, read when this opens. The iPhone to come: the editor's own drawing, with
   what is changed here in it. Android: pictures of its pages. It only shows; nothing is changed from it. */
(function () {
  var T = window.waqarTabs, box = T && T.view; if (!box) return;
  var D = null, S = null, P = null, side = 'live', os = 'ios', at = {}, started = false;
  var KEYS = { home_sections: 'ترتيب الرئيسية', announcement: 'رسالة داخل التطبيق', features: 'المميزات', strings: 'كلام التطبيق', adhan_sounds: 'المؤذنين', tajweed_button: 'زر التجويد', more_rows: 'صفحة المزيد', pages: 'صفحات جديدة', adhkar: 'الأذكار', share_texts: 'نصوص المشاركة',
    daily: 'آية ودعاء اليوم', occasions: 'المناسبات', reciters: 'القرّاء', reminders: 'التذكيرات', custom_reminders: 'تذكيرات من عندك', prayer_offsets: 'أوقات الصلاة', colors: 'الألوان', look: 'الشكل والأحجام', defaults: 'الاختيارات الأولى', numbers: 'الأرقام', lists: 'القوائم', panel_widget: 'ويدجت «من وقار»', names_of_allah: 'أسماء الله الحسنى', wallet_cards: 'بطاقات المحفظة', languages: 'اللغات', cities: 'المدن', umrah_points: 'أماكن العمرة' };
  var DRAWN = [['home', 'الرئيسية'], ['reader', 'المصحف'], ['adhkar', 'الأذكار'], ['qibla', 'القبلة'], ['more', 'المزيد'], ['calendar', 'التقويم'], ['ramadan', 'رمضان'], ['share', 'المشاركة']];
  function el(t, c, x) { var e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; }
  function day(d) { return new Date(d).toLocaleDateString('ar-SA-u-ca-gregory-nu-latn', { day: 'numeric', month: 'long' }); }
  function older(a, b) { a = a.split('.').map(Number); b = b.split('.').map(Number); for (var i = 0; i < 3; i++) if ((a[i] || 0) !== (b[i] || 0)) return (a[i] || 0) < (b[i] || 0); return false; }

  function get(u) { return fetch(u, { cache: 'no-store' }).then(function (r) { if (!r.ok) throw 0; return r.json(); }); }
  function read() {
    get('/now/now.json').then(function (d) { D = d; draw(); }).catch(function () { box.querySelector('.aw-nin').append(el('p', 'aw-nq', 'ما قدرت أفتح الصفحة. حدّثها إذا رجع النت.')); });
    get('https://itunes.apple.com/lookup?bundleId=com.saudux.waqar&country=sa').then(function (d) { S = d.results[0] || false; draw(); }).catch(function () { S = false; draw(); });
    get('https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/app_config?select=key,updated_at&order=updated_at.desc&apikey=sb_publishable_R-BG_tD3-9CVAU3rL2yFwQ_nak88-jo').then(function (d) { P = d; draw(); }).catch(function () { P = []; draw(); });
  }

  function phone(kind, name, screens) {
    var w = el('div', 'aw-nph aw-' + kind), f = el('div', 'aw-nf'), s = el('div', 'aw-ns'), chips = el('div', 'aw-nc'), k = kind + side;
    if (at[k] === undefined || at[k] >= screens.length) at[k] = 0;
    function show(i) {
      at[k] = i; var x = screens[i]; s.replaceChildren(); s.scrollTop = 0;
      if (x.img) { var im = el('img'); im.src = x.img; im.alt = name + '، ' + x.name; im.decoding = 'async'; s.append(im); }
      else { var pg = el('div', 'pgc'); s.append(pg); requestAnimationFrame(function () { if (!pg.isConnected) return; f.style.setProperty('--u', f.clientWidth / 402 + 'px'); put(pg, frame(x.key, 0), pg.clientWidth / 390, x.key, 0); pg.inert = true; roof(pg, x.key); }); }
      chips.querySelectorAll('button').forEach(function (b, n) { b.setAttribute('aria-pressed', String(n === i)); });
    }
    screens.forEach(function (x, i) { var b = el('button', '', x.name); b.type = 'button'; b.onclick = function () { show(i); }; chips.append(b); });
    f.append(s, el('i', 'aw-cam')); w.append(f, chips); show(at[k]);
    w.go = function (key) { var i = screens.findIndex(function (x) { return x.key === key; }); if (i < 0) return; show(i); if (innerWidth < 1000) w.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth', block: 'start' }); };
    return w;
  }
  /** The strip under the island in the page's own colour, as the editor paints it. */
  function roof(pg, key) {
    try {
      var s = pg.querySelector('.S'), l = s.querySelector('.sl'), m = l && l.className.match(/im-([\w-]+)/), bg = getComputedStyle(s).backgroundColor, c = (m && PGS[m[1]] && PGS[m[1]].c0) || [bg];
      pg.style.background = 'linear-gradient(90deg,' + (c.length > 1 ? c.join() : c[0] + ',' + c[0]) + ') 0 0/100% calc(var(--st) + 2px) no-repeat,' + bg;
    } catch (e) { /* plain, then */ }
  }
  function changes(list, ph, has) {
    var u = el('ul', 'aw-nl');
    list.forEach(function (c) {
      var li = el('li'), can = c[0] && has(c[0]), b = el(can ? 'button' : 'span', 'aw-nr'); b.append(el('span', '', c[1]));
      if (c[2] === 0) b.append(el('em', '', 'ما انبنى للحين')); if (can) { b.type = 'button'; b.append(el('u', '', 'شوفها')); b.onclick = function () { ph.go(c[0]); }; }
      li.append(b); u.append(li);
    });
    return u;
  }
  function head(t, tag, on, line) { var h = el('div', 'aw-nh'), r = el('div'); r.append(el('h2', '', t), el('em', on ? 'aw-on' : '', tag)); h.append(r, el('p', '', line)); return h; }

  function ios() {
    var c = el('section', 'aw-ncard'); c.dataset.os = 'ios';
    if (side === 'live') {
      if (S === null) { c.append(head('آيفون', '…', false, 'أقرا من متجر أبل')); return c; }
      if (!S) { c.append(head('آيفون', 'ما قدرت أقراه', false, 'متجر أبل ما رد. حدّث الصفحة وجرّب.')); return c; }
      c.append(head('آيفون ' + S.version, 'في المتجر', true, 'نزلت ' + day(S.currentVersionReleaseDate) + (S.userRatingCount ? '، وتقييمها ' + S.averageUserRating.toFixed(1) + ' من ' + S.userRatingCount : '')));
      var shots = (S.screenshotUrls || []).map(function (u, i) { return { name: String(i + 1), img: u.replace(/\/[0-9]+x[0-9]+bb/, '/600x1300bb') }; });
      var b = el('div', 'aw-nb'); if (shots.length) b.append(phone('ip', 'آيفون', shots));
      var t = el('div', 'aw-nt'); t.append(el('h3', '', 'وش كتبت في آخر تحديث'), notes(S.releaseNotes || ''), el('p', 'aw-nq', 'الصور من صفحتك في متجر أبل، وممكن تكون أقدم من النسخة.')); b.append(t); c.append(b);
      return c;
    }
    var n = LOG.length, i = D.ios, out = S && !older(S.version, i.next);
    c.append(head('آيفون ' + i.next, out ? 'نزلت في المتجر' : 'ما نزلت للحين', out, 'آخر نسخة تجربة ' + i.build + '، ' + day(i.buildDate)));
    var bb = el('div', 'aw-nb'), ph = phone('ip', 'آيفون', DRAWN.map(function (x) { return { key: x[0], name: x[1] }; })), tt = el('div', 'aw-nt');
    tt.append(el('p', 'aw-nq', n ? 'الرسم فيه تغييراتك اللي ما نشرتها (' + n + ').' : 'رسم من اللوحة، ويتغيّر مع تعديلاتك هنا.'), el('h3', '', 'الجديد عن نسخة المتجر'), changes(i.changes, ph, function (k) { return DRAWN.some(function (x) { return x[0] === k; }); }));
    bb.append(ph, tt); c.append(bb); return c;
  }
  function notes(x) { var u = el('ul', 'aw-nl'); x.split(/\n+|(?=قسم جديد)/).map(function (l) { return l.replace(/^[•\s]+/, '').trim(); }).filter(function (l) { return l && !/:$/.test(l); }).forEach(function (l) { var li = el('li'), s = el('span', 'aw-nr'); s.append(el('span', '', l)); li.append(s); u.append(li); }); return u; }
  function android() {
    var c = el('section', 'aw-ncard'), a = D.android; c.dataset.os = 'android';
    if (side === 'live' && !a.store) {
      c.append(head('أندرويد', 'مو في المتجر', false, 'ما نزل في قوقل بلاي للحين')); var e = el('div', 'aw-ne');
      e.append(el('p', '', 'ما فيه أحد عنده نسخة الأندرويد إلا اللي أرسلت له ملف التجربة.')); var b = el('button', '', 'شوف نسخة التجربة'); b.type = 'button'; b.onclick = function () { side = 'next'; draw(true); }; e.append(b); c.append(e); return c;
    }
    c.append(head('أندرويد', a.store ? 'في المتجر' : 'نسخة تجربة ' + a.build, !!a.store, day(a.buildDate) + (a.store ? '' : '، ما نزلت في قوقل بلاي')));
    var bb = el('div', 'aw-nb'), ph = phone('an', 'أندرويد', a.screens.map(function (x) { return { key: x[0], name: x[1], img: '/now/' + x[0] + '.webp' }; })), t = el('div', 'aw-nt'), d = el('ul', 'aw-nd');
    a.differs.forEach(function (x) { d.append(el('li', '', x)); });
    t.append(el('p', 'aw-nq', 'صور من تطبيق الأندرويد نفسه، وما تتغير مع تعديلاتك.'), el('h3', '', 'اللي فيها'), changes(a.changes, ph, function () { return true; }), el('h3', '', 'يختلف عن الآيفون'), d); bb.append(ph, t); c.append(bb); return c;
  }
  function published() {
    var c = el('section', 'aw-ncard aw-np'), reach = S && !older(S.version, D.panelFrom); c.append(el('h2', '', 'آخر ما نشرته من اللوحة'));
    c.append(el('p', reach ? 'aw-nq' : 'aw-nwarn', S === null ? 'لحظة' : reach ? 'يوصل لكل من عنده نسخة ' + D.panelFrom + ' أو أحدث.' : S ? 'ما يوصل للناس للحين. نسخة المتجر ' + S.version + ' ما تقرا اللوحة، وأول نسخة تقراها ' + D.panelFrom + '. أول ما تنزل ويحدّثون، يوصلهم كل اللي نشرته.' : 'يوصل للناس من نسخة ' + D.panelFrom + '.'));
    if (P && P.length) { var u = el('ul', 'aw-nl aw-two'); P.forEach(function (x) { var li = el('li'), s = el('span', 'aw-nr'); s.append(el('span', '', KEYS[x.key] || x.key), el('time', '', day(x.updated_at))); li.append(s); u.append(li); }); c.append(u); } else if (P) c.append(el('p', 'aw-nq', 'ما فيه شي منشور، أو ما قدرت أقراه.'));
    return c;
  }
  function seg(name, items, v, act) { var g = el('div', 'aw-nseg aw-' + (name || 'side')); g.setAttribute('role', 'group'); items.forEach(function (x) { var b = el('button', '', x[1]); b.type = 'button'; b.setAttribute('aria-pressed', String(x[0] === v)); b.onclick = function () { act(x[0]); }; g.append(b); }); return g; }
  function draw(move) {
    if (!D) return; var w = box.querySelector('.aw-nin'), y = box.scrollTop; w.replaceChildren();
    var back = el('button', 'aw-nback', 'البداية'); back.type = 'button'; back.onclick = function () { T.set('h'); };
    var bar = el('div', 'aw-nbar'); bar.append(seg('', [['live', 'عند الناس الحين'], ['next', 'النسخة الجاية']], side, function (v) { side = v; draw(true); }), seg('os', [['ios', 'آيفون'], ['android', 'أندرويد']], os, function (v) { os = v; draw(true); }));
    var pair = el('div', 'aw-npair' + (move ? ' aw-mv' : '')); pair.dataset.os = os; pair.append(ios(), android());
    w.append(back, el('h1', '', 'التطبيق الحين'), bar, pair, published()); box.scrollTop = y;
  }
  function open() { if (!started) { started = true; box.append(el('div', 'aw-nin')); read(); } else draw(); }
  addEventListener('waqar:tab', function (e) { if (e.detail === 'v') open(); });
  if (T.now === 'v') { var t = 0; (function w() { try { if (typeof frame === 'function' && document.getElementById('page').children.length) return open(); } catch (e) { /* not yet */ } if (++t < 400) setTimeout(w, 50); })(); }
})();
