(function () {
  var top = document.querySelector('header.top');
  if (!top || document.getElementById('nts')) return;
  var PEN = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 20h4L19 9l-4-4L4 16v4zM13.5 6.5l4 4"/></svg>';
  var INBOX = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 13l2.5-7.5h11L20 13v5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18z"/><path d="M4 13h4.5l1.2 2.2h4.6l1.2-2.2H20"/></svg>';
  var SPARK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M11 4l1.8 5.2L18 11l-5.2 1.8L11 18l-1.8-5.2L4 11l5.2-1.8zM18.5 15.5l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8z"/></svg>';
  var LEAF = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="4" y="4" width="16" height="16" rx="4"/><path d="M8 14c1.5-4 6.5-4 8 0M12 8.5v0"/></svg>';
  var HOUSE = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 11l8-6.5 8 6.5V19a1 1 0 0 1-1 1h-4.5v-5.500h-5V20H5a1 1 0 0 1-1-1z"/></svg>';
  // The start page and the bar of tabs (2026-12-28, owner: «حسّن لوحة الإدارة … سهلة لي»): `home` is a page of this document, not a frame.
  // D267: four tabs («التجويد» was taken away on 2026-12-28 by the owner; its page is still at /tajweed-notes/). Each page but the editor is a frame, made when it is first opened.
  var TABS = { a: ['/assistant/', 'المساعد', '#assistant'], s: ['/names/', 'أسماء الله الحسنى', '#names'], n: ['/notes/', 'الملاحظات وبطاقات المشاركة', '#notes'] };
  var ORDER = ['h', 'e', 'a', 's', 'n'], HASH = { h: '', e: '#edit', a: '#assistant', s: '#names', n: '#notes', v: '#app' }, now = '';
  document.body.classList.add('wq');
  var seg = document.createElement('div');
  seg.className = 'tabs'; seg.id = 'tabs'; seg.setAttribute('role', 'tablist'); seg.setAttribute('aria-label', 'اللوحة');
  seg.innerHTML = '<span class="k" aria-hidden="true"></span><img src="/icon-192.png" alt="" width="40" height="40"><button type="button" data-v="h" role="tab" aria-selected="false">' + HOUSE + 'البداية</button>' +
    '<button type="button" data-v="e" role="tab" aria-selected="false">' + PEN + 'التعديل<span class="dot" hidden></span></button>' +
    '<button type="button" data-v="a" role="tab" aria-selected="false">' + SPARK + 'المساعد</button>' +
    '<button type="button" data-v="s" role="tab" aria-selected="false">' + LEAF + 'الأسماء</button>' +
    '<button type="button" data-v="n" role="tab" aria-selected="false">' + INBOX + 'الملاحظات<span class="dot" hidden></span></button>';
  document.body.appendChild(seg);
  var box = document.createElement('section');
  box.id = 'nts'; box.setAttribute('aria-label', 'الملاحظات وبطاقات المشاركة');
  document.body.appendChild(box);
  var home = document.createElement('div'); home.id = 'hm'; box.appendChild(home);
  // «التطبيق الحين», a page behind «البداية» (now.js draws it).
  var view = document.createElement('div'); view.id = 'now'; box.appendChild(view);
  var frames = { h: home, v: view };
  function load(v) {
    if (frames[v]) return;
    var f = frames[v] = document.createElement('iframe');
    f.src = TABS[v][0]; f.title = TABS[v][1];
    box.appendChild(f);
  }
  function place() { document.documentElement.style.setProperty('--th', Math.round(top.getBoundingClientRect().bottom) + 'px'); }
  if (window.ResizeObserver) new ResizeObserver(place).observe(top);
  addEventListener('resize', place); place();
  function set(v) {
    if (v !== 'e' && !frames[v]) load(v);
    var first = now !== v, from = now === 'v' ? .5 : ORDER.indexOf(now), to = v === 'v' ? .5 : ORDER.indexOf(v), mark = v === 'v' ? 'h' : v; now = v;
    seg.style.setProperty('--i', ORDER.indexOf(mark));
    document.body.classList.toggle('nts', v !== 'e');
    document.body.dataset.tab = v;
    box.setAttribute('aria-label', v === 'h' ? 'البداية' : v === 'v' ? 'التطبيق الحين' : v === 'e' ? '' : TABS[v][1]);
    Object.keys(frames).forEach(function (k) { frames[k].hidden = k !== v; });
    seg.querySelectorAll('button').forEach(function (b) { var s = b.dataset.v === mark; b.classList.toggle('on', s); b.setAttribute('aria-selected', String(s)); });
    requestAnimationFrame(place);
    if (TABS[v]) setTimeout(function () { try { frames[v].contentWindow.dispatchEvent(new Event('resize')); } catch (e) {} }, 60);
    if (location.hash !== HASH[v]) history.replaceState(null, '', location.pathname + location.search + HASH[v]);
    // The new page comes from the side its tab is on; the first one when the panel opens does not move.
    if (first && from >= 0) {
      var el = v === 'e' ? document.querySelector('.lay') : frames[v], c = v === 'e' ? 'in-e' : to > from ? 'in-l' : 'in-r';
      el.classList.remove('in-e', 'in-l', 'in-r'); void el.offsetWidth; el.classList.add(c);
      setTimeout(function () { el.classList.remove(c); }, 420);
    }
    if (first) dispatchEvent(new CustomEvent('waqar:tab', { detail: v }));
  }
  /** For the start page: go to a tab; `then(window)` runs inside its frame once it is ready. */
  window.waqarTabs = { set: set, home: home, view: view, get now() { return now; }, inside: function (v, then) {
    set(v); var f = frames[v], n = 0;
    (function wait() { var ok = false; try { ok = f.contentDocument.readyState === 'complete' && f.contentWindow.location.href !== 'about:blank' && then(f.contentWindow) !== false; } catch (e) { ok = false; } if (!ok && ++n < 60) setTimeout(wait, 100); })();
  } };
  seg.addEventListener('click', function (e) { var b = e.target.closest('button'); if (b) set(b.dataset.v); });
  addEventListener('message', function (e) {
    if (e.origin !== location.origin || !e.data) return;
    if (typeof e.data.waqarGo === 'string' && ORDER.indexOf(e.data.waqarGo) >= 0) { set(e.data.waqarGo); return; }
    var n = typeof e.data.waqarNotes === 'number' ? e.data.waqarNotes : null;
    if (n === null) return;
    var d = seg.querySelector('[data-v="n"] .dot');
    d.hidden = !(n > 0); d.textContent = n > 99 ? '99+' : String(n);
    window.waqarTabs.notes = n; dispatchEvent(new Event('waqar:notes'));
  });
  function fromHash() { return Object.keys(HASH).find(function (v) { return HASH[v] === location.hash; }) || 'h'; }
  addEventListener('hashchange', function () { set(fromHash()); });
  set(fromHash());
  // It counts what is new for its tab.
  // The others are made ready after it, so a tab does not open empty.
  ['n', 'a', 's'].forEach(function (v, i) { setTimeout(function () { if (!frames[v]) { load(v); frames[v].hidden = now !== v; } }, 2500 + i * 900); });
})();

/* The start page: search, what waits, what is done most, then everything by what it is for. It only opens places of the
   editor and the other tabs; it changes nothing itself. */
(function () {
  var T = window.waqarTabs, home = T && T.home; if (!home) return;
  var GROUPS = [
    ['الشكل والرئيسية', ['home', 'photos', 'color', 'words', 'more', 'pages', 'flag']],
    ['الرسائل والتنبيهات', ['inapp', 'rem']],
    ['الصلاة والأذان', ['adhan', 'pray', 'city', 'occ']],
    ['القرآن والأذكار', ['rec', 'adhk', 'adsec', 'daily']],
    ['المشاركة والويدجت', ['bg', 'sht', 'wal', 'wid']],
    ['اللغات والعمرة', ['lang', 'umr']]
  ];
  var MOST = [['inapp', 'رسالة للناس', 'تطلع فوق الرئيسية'], ['home', 'ترتيب الرئيسية', 'تقدّم وتأخّر وتخفي'], ['photos', 'صورة الرئيسية', 'النهارية والداكنة'],
    ['words', 'كلام التطبيق', 'أي كلمة مكتوبة'], ['rem', 'التذكيرات', 'الكلام والوقت'], ['color', 'الألوان', 'الفاتح والداكن']];
  // These cannot reach the apps from here: they need a new version, or a request.
  var LATER = ['icon', 'name', 'perm', 'store', 'push', 'look', 'fine'];
  var NOTES = { photos: 'hb', bg: 'bg' }, q = '', drawn = false;
  function el(t, c, x) { var e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; }
  function sec(id) { return SEC.find(function (s) { return s.id === id; }); }
  // The link adds which versions read it; the section's own page says that.
  function about(s) { return s.d.split('. ')[0]; }
  function icon(id) { var i = el('i'); i.innerHTML = A(sec(id).i, 22); return i; }
  var ARROW = '<svg class="ar" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M14 6l-6 6 6 6"/></svg>';
  function ready() { try { return typeof SEC !== 'undefined' && typeof goP === 'function' && typeof A === 'function' && document.getElementById('page').children.length > 0; } catch (e) { return false; } }

  function open(id) {
    if (NOTES[id]) return T.inside('n', function (w) { var b = w.document.querySelector('.nt[data-t="' + NOTES[id] + '"]'); if (!b) return false; b.click(); });
    T.set('e');
    var b = el('button'); b.dataset.sec = id; b.hidden = true; document.body.appendChild(b); b.click(); b.remove();
  }
  function page(p) { T.set('e'); goP(p); if (innerWidth >= 1000) { setM(1); pageR(); } }
  function ask(text) { T.inside('a', function (w) { var x = w.document.getElementById('text'); if (!x) return false; if (text) { x.value = text; x.dispatchEvent(new w.Event('input', { bubbles: true })); } x.focus(); }); }

  function row(name, note, act, i) {
    var b = el('button', 'hr'), t = el('span'); b.type = 'button'; if (i) b.append(i);
    t.append(el('b', '', name)); if (note) t.append(el('small', '', note)); b.append(t); b.insertAdjacentHTML('beforeend', ARROW); b.onclick = act; return b;
  }
  function group(title, rows) { var g = el('section', 'hg'), c = el('div', 'hc'); g.append(el('h2', '', title)); rows.forEach(function (r) { c.append(r); }); g.append(c); return g; }

  var top = el('div', 'ht'), wait = el('div', 'hw'), body = el('div', 'hb'), inp = el('input');
  function build() {
    var f = el('label', 'hs'); f.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" aria-hidden="true"><circle cx="11" cy="11" r="6.500"/><path d="m16 16 4.500 4.500"/></svg>';
    inp.type = 'search'; inp.id = 'hq'; inp.placeholder = 'مثلًا: المؤذن، لون، رسالة'; inp.setAttribute('aria-label', 'وش تبي تغيّر؟'); inp.autocomplete = 'off'; inp.enterKeyHint = 'search';
    inp.oninput = function () { q = inp.value.trim(); draw(); };
    inp.onkeydown = function (e) { if (e.key === 'Escape') { inp.value = q = ''; draw(); } if (e.key === 'Enter') { var b = body.querySelector('button'); if (q && b) b.click(); } };
    f.append(inp, el('kbd', '', '/')); top.append(el('h1', '', 'وش تبي تغيّر؟'), f);
    var w = el('div', 'hin'); w.append(top, wait, body); home.append(w);
  }
  function waiting() {
    var n = LOG.length, m = T.notes || 0;
    if (wait.dataset.n === n + ':' + m) return;   // drawn again only when a number changed, so it comes in once
    wait.dataset.n = n + ':' + m; wait.replaceChildren();
    if (n) wait.append(card('y', String(n), n === 1 ? 'تغيير ما انتشر' : n === 2 ? 'تغييرين ما انتشروا' : 'تغييرات ما انتشرت', 'راجع وانشر', function () { review(); }));
    if (m) wait.append(card('', String(m), m === 1 ? 'ملاحظة جديدة من الناس' : 'ملاحظات جديدة من الناس', 'اقرأ ورد', function () { T.set('n'); }));
  }
  function pop(d) { d.classList.remove('pop'); void d.offsetWidth; d.classList.add('pop'); }
  function card(c, n, t, act, go) { var b = el('button', 'hn ' + c); b.type = 'button'; b.append(el('em', '', n), el('b', '', t), el('span', '', act)); b.onclick = go; return b; }

  function draw() {
    if (q) return results();
    body.replaceChildren(); body.className = 'hb';
    var app = el('button', 'ngo'), tw = el('span', 'two'), nm = el('span'); app.type = 'button'; tw.append(el('i'), el('i')); nm.append(el('b', '', 'التطبيق الحين'), el('small', '', 'وش عند الناس، ووش الجاي، بالآيفون والأندرويد')); app.append(tw, nm); app.insertAdjacentHTML('beforeend', ARROW); app.onclick = function () { T.set('v'); }; body.append(app, notices(), tajweed());
    var most = el('div', 'hm');
    MOST.forEach(function (m) { var b = el('button'), t = el('span'); b.type = 'button'; t.append(el('b', '', m[1]), el('small', '', m[2])); b.append(icon(m[0]), t); b.onclick = function () { open(m[0]); }; most.append(b); });
    var g = el('section', 'hg wide'); g.append(el('h2', '', 'الأكثر استخدامًا'), most); body.append(g);
    var all = el('div', 'ha');
    GROUPS.forEach(function (x) {
      var rows = x[1].map(function (id) { var s = sec(id); return row(s.n, about(s), function () { open(id); }, icon(id)); });
      if (x[1][0] === 'rec') { var i = el('i'); i.innerHTML = A('page', 22); rows.push(row('أسماء الله الحسنى', 'الأسماء وصورها وآياتها', function () { T.set('s'); }, i)); }
      all.append(group(x[0], rows));
    });
    body.append(all);
    var d = el('details', 'hl'); d.append(el('summary', '', 'أشياء ما تتغير من اللوحة مباشرة'));
    var c = el('div', 'hc'); LATER.forEach(function (id) { var s = sec(id); c.append(row(s.n, waqarWhy(id), function () { open(id); }, icon(id))); }); d.append(c); body.append(d);
  }
  /* D273: the tajweed colours, shown or hidden for everyone from here at once (its own row `tajweed_button`). Showing asks first. */
  var tj = { on: null, busy: false, asks: false, says: '' }, tjBox = el('section', 'tj'), tjRead = false;
  function tajweed() { if (!tjRead) { tjRead = true; tjDraw(); tjLoad(); } return tjBox; }
  function tjPanel() {
    if (window.WaqarPanel) return Promise.resolve(window.WaqarPanel);
    return new Promise(function (ok, no) { var x = document.createElement('script'); x.src = '/assistant/panel.js'; x.onload = function () { ok(window.WaqarPanel); }; x.onerror = function () { x.remove(); no(new Error('تعذّر الاتصال. حاول مرة أخرى')); }; document.head.append(x); });
  }
  function tjLoad() {
    return tjPanel().then(function (W) { return W.rows(); }).then(function (all) { tj.on = all.tajweed_button === true; tj.says = ''; }).catch(function (e) { tj.says = e.message; }).then(tjDraw);
  }
  function tjSet(on) {
    tj.asks = false; tj.busy = true; tj.says = ''; tjDraw();
    var W, was;
    tjPanel().then(function (x) { W = x; return W.rows(); }).then(function (all) { was = all.tajweed_button; return W.publish({ tajweed_button: on }, { tajweed_button: was }); })
      .then(function (all) { tj.on = all.tajweed_button === true; tj.says = tj.on ? 'ظهر الزر. يصل إلى المستخدم عندما يفتح التطبيق' : 'اختفى الزر. يصل إلى المستخدم عندما يفتح التطبيق'; })
      .catch(function (e) { tj.says = e.code === 'signin' ? 'سجّل دخولك من «الملاحظات» أولًا، ثم ارجع إلى هنا' : e.message; })
      .then(function () { tj.busy = false; tjDraw(); });
  }
  function tjDraw() {
    var d = el('div', 'tjr'), dots = el('i', 'tjd'), t = el('span'), b = el('button', 'tjs'); for (var i = 0; i < 4; i++) dots.append(el('u'));
    t.append(el('b', '', 'ألوان التجويد'), el('small', '', tj.on === null ? (tj.says ? 'لم تُقرأ الحالة' : 'جارٍ القراءة…') : tj.on ? 'ظاهرة للجميع في المصحف' : 'مخفية عن الجميع'));
    b.type = 'button'; b.setAttribute('role', 'switch'); b.setAttribute('aria-checked', String(!!tj.on)); b.setAttribute('aria-label', 'ألوان التجويد'); b.disabled = tj.busy || tj.on === null; b.append(el('s'));
    b.onclick = function () { if (tj.on) tjSet(false); else { tj.asks = !tj.asks; tjDraw(); } };
    d.append(dots, t, b); tjBox.replaceChildren(d); tjBox.classList.toggle('busy', tj.busy);
    if (tj.asks) {
      var q = el('div', 'tjq'), yes = el('button', 'y', 'أظهرها للجميع'), no = el('button', '', 'إلغاء'); yes.type = no.type = 'button';
      yes.onclick = function () { tjSet(true); }; no.onclick = function () { tj.asks = false; tjDraw(); };
      q.append(el('p', '', 'سيظهر زر التجويد في المصحف لكل من عنده النسخة التي فيها الألوان. تأكد أولًا أن الشيخ اعتمدها.'), yes, no); tjBox.append(q);
    }
    if (tj.says) { var n = el('p', 'tjn', tj.says); n.setAttribute('role', 'status'); tjBox.append(n); if (tj.on === null) { var a = el('button', 'tja', 'حاول مرة أخرى'); a.type = 'button'; a.onclick = function () { tj.says = ''; tjDraw(); tjLoad(); }; tjBox.append(a); } }
  }
  /* D278: a notification on this device for every new note. The device's address is kept in `owner_push`, which only the owner's
     sign-in reaches; `feedback-notify` sends to it. On an iPhone it works only from the Home Screen icon (Apple's rule). */
  var nt = { on: null, busy: false, says: '', bad: false }, ntBox = el('section', 'tj'), ntRead = false;
  var PUSH = 'https://oirphxkoynjmqwaloexa.supabase.co/functions/v1/feedback-notify';
  function notices() { if (!ntRead) { ntRead = true; ntDraw(); ntLoad(); } return ntBox; }
  function ntCan() { return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window; }
  function ntHere() { return navigator.serviceWorker.getRegistration('/').then(function (g) { return g ? g.pushManager.getSubscription() : null; }); }
  function ntFail(e) { nt.bad = true; nt.says = e && e.code === 'signin' ? 'سجّل دخولك من «الملاحظات» أولًا، ثم ارجع إلى هنا' : e && e.code ? e.message : 'تعذّر الاتصال. حاول مرة أخرى'; }
  function ntSay(t) { var e = new Error(t); e.code = 'say'; return e; }
  // The owner's own request, with the sign-in made in «الملاحظات».
  function ntAsk(url, method, data, more) {
    return tjPanel().then(function (W) { return W.token().then(function (k) {
      return W.net(url, { method: method, headers: Object.assign({ apikey: W.KEY, Authorization: 'Bearer ' + k, 'Content-Type': 'application/json' }, more), body: data && JSON.stringify(data) });
    }); }).then(function (r) { if (!r.ok) throw ntSay('تعذّر حفظ التنبيه. حاول بعد قليل'); return r; });
  }
  function ntRow(sub) { return '/rest/v1/owner_push?endpoint=eq.' + encodeURIComponent(sub.endpoint); }
  function ntLoad() {
    if (!ntCan()) { nt.on = false; return ntDraw(); }
    var sub;
    return ntHere().then(function (s) {
      sub = s; if (!s || Notification.permission !== 'granted') return false;
      return tjPanel().then(function (W) { return ntAsk(W.SB + ntRow(sub) + '&select=endpoint', 'GET'); }).then(function (r) { return r.json(); }).then(function (x) { return x.length > 0; });
    }).then(function (on) { nt.on = on; }).catch(function (e) { nt.on = false; ntFail(e); }).then(ntDraw);
  }
  function ntOn() {
    // The question comes straight from the tap: Safari refuses it after a wait.
    var asked = Notification.requestPermission(), W, sub;
    nt.busy = true; nt.says = ''; nt.bad = false; ntDraw();
    asked.then(function (p) {
      if (p !== 'granted') throw ntSay('التنبيهات ممنوعة لهذه اللوحة. اسمح بها من إعدادات الجوال، ثم حاول مرة أخرى');
      return tjPanel();
    }).then(function (x) { W = x; return W.token(); })
      .then(function () { return navigator.serviceWorker.register('/sw.js', { scope: '/' }); }).then(function () { return navigator.serviceWorker.ready; })
      .then(function (g) { return W.net(PUSH, { cache: 'no-store' }).then(function (r) { if (!r.ok) throw ntSay('خدمة التنبيه لا ترد الآن. حاول بعد قليل'); return r.json(); }).then(function (k) {
        var raw = Uint8Array.from(atob(k.key.replace(/-/g, '+').replace(/_/g, '/')), function (c) { return c.charCodeAt(0); });
        return g.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: raw });
      }); })
      .then(function (s) { sub = s.toJSON(); return ntAsk(W.SB + '/rest/v1/owner_push?on_conflict=endpoint', 'POST', { endpoint: sub.endpoint, p256dh: sub.keys.p256dh, auth: sub.keys.auth }, { Prefer: 'resolution=merge-duplicates' }); })
      .then(function () { nt.on = true; return ntTry(); })
      .catch(ntFail).then(function () { nt.busy = false; ntDraw(); });
  }
  function ntTry() { return ntAsk(PUSH, 'POST', { test: true }).then(function (r) { return r.json(); }).then(function (a) { nt.bad = !a.sent; nt.says = a.sent ? 'أرسلنا لك تنبيه تجربة الآن' : 'لم يُرسل تنبيه التجربة. أوقف الزر وشغّله من جديد'; }); }
  function ntOff() {
    nt.busy = true; nt.says = ''; nt.bad = false; ntDraw();
    ntHere().then(function (s) {
      if (!s) return;
      return tjPanel().then(function (W) { return ntAsk(W.SB + ntRow(s), 'DELETE'); }).then(function () { return s.unsubscribe(); });
    }).then(function () { nt.on = false; }).catch(ntFail).then(function () { nt.busy = false; ntDraw(); });
  }
  function ntDraw() {
    var d = el('div', 'tjr'), i = el('i', 'ntd'), t = el('span'), b = el('button', 'tjs'), can = ntCan();
    i.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 9.500a6 6 0 0 1 12 0c0 5 2 6.500 2 6.500H4s2-1.500 2-6.500M10 19.500a2.200 2.200 0 0 0 4 0"/></svg>';
    t.append(el('b', '', 'تنبيه الملاحظات الجديدة'), el('small', '', !can ? 'غير متاح من هذه الصفحة' : nt.on === null ? 'جارٍ القراءة…' : nt.on ? 'يصلك تنبيه على هذا الجهاز' : 'متوقف على هذا الجهاز'));
    b.type = 'button'; b.setAttribute('role', 'switch'); b.setAttribute('aria-checked', String(!!nt.on)); b.setAttribute('aria-label', 'تنبيه الملاحظات الجديدة'); b.disabled = !can || nt.busy || nt.on === null; b.append(el('s'));
    b.onclick = function () { if (nt.on) ntOff(); else ntOn(); };
    d.append(i, t, b); ntBox.replaceChildren(d); ntBox.classList.toggle('busy', nt.busy);
    var says = can ? nt.says : /iPhone|iPad/.test(navigator.userAgent) ? 'في الآيفون: افتح اللوحة في سفاري، واضغط زر المشاركة، ثم «إضافة إلى الشاشة الرئيسية». افتحها من أيقونتها، وستجد هذا الزر يعمل.' : 'هذا المتصفح لا يدعم التنبيهات. جرّب كروم أو سفاري.';
    if (says) { var n = el('p', 'tjn', says); n.setAttribute('role', 'status'); ntBox.append(n); }
    if (nt.on && !nt.busy) { var a = el('button', 'tja', 'أرسل تنبيه تجربة'); a.type = 'button'; a.onclick = function () { nt.busy = true; nt.says = ''; ntDraw(); ntTry().catch(ntFail).then(function () { nt.busy = false; ntDraw(); }); }; ntBox.append(a); }
  }
  if ('serviceWorker' in navigator) navigator.serviceWorker.addEventListener('message', function (e) { if (e.data && e.data.waqar === 'open' && e.data.url === '/#notes') T.inside('n', function (w) { w.document.dispatchEvent(new Event('visibilitychange')); }); });
  function waqarWhy(id) { return id === 'store' ? 'يحتاج مراجعة من أبل وقوقل' : id === 'look' || id === 'fine' ? 'اطلبها من «المساعد» وتوصل' : 'يحتاج نسخة جديدة في المتجر'; }

  function results() {
    var had = body.className.indexOf('res') >= 0; body.replaceChildren(); body.className = 'hb res' + (had ? ' on' : '');
    var n = norm(q), seen = {}, rows = [];
    var hit = SEC.filter(function (s) { return s.id !== 'notes' && s.id !== 'wish' && norm(s.n + ' ' + (s.kw || '')).indexOf(n) >= 0; });
    find(q).concat(hit).forEach(function (s) { if (seen[s.id] || s.id === 'notes' || s.id === 'wish') return; seen[s.id] = 1; rows.push(row(s.n, LATER.indexOf(s.id) >= 0 ? waqarWhy(s.id) : about(s), function () { open(s.id); }, icon(s.id))); });
    if (norm('تنبيه الملاحظات الجديدة اشعارات تنبيهات').indexOf(n) >= 0) body.append(notices());
    if (norm('الوان التجويد زر التجويد المصحف').indexOf(n) >= 0) body.append(tajweed());
    if (norm('اسماء الله الحسنى اسم اليوم').indexOf(n) >= 0) rows.push(row('أسماء الله الحسنى', 'الأسماء وصورها وآياتها', function () { T.set('s'); }));
    if (rows.length) body.append(group('التعديلات', rows.slice(0, 6)));
    var pages = Object.keys(PN).filter(function (p) { return p !== 'notes' && p !== 'wish' && norm(PN[p]).indexOf(n) >= 0; }).slice(0, 5);
    if (pages.length) body.append(group('صفحات التطبيق', pages.map(function (p) { return row(PN[p], 'شوفها وعدّل اللي فيها', function () { page(p); }); })));
    if (n.length > 1) {
      var words = KL.filter(function (k) { return norm(k).indexOf(n) >= 0; }).slice(0, 6);
      if (words.length) body.append(group('كلام مكتوب في التطبيق', words.map(function (k) { return row(k.length > 70 ? k.slice(0, 70) + '…' : k, 'غيّر هالكلام', function () { T.set('e'); var b = el('button'); b.dataset.word = KL.indexOf(k); b.hidden = true; document.body.appendChild(b); b.click(); b.remove(); }); })));
    }
    var said = q; body.append(group(body.children.length ? 'أو قلها للمساعد' : 'ما لقيت شيء بهالاسم، قلها للمساعد', [row('«' + said + '»', 'يجهّز لك التغيير وتراجعه قبل ما ينتشر', function () { ask(said); })]));
  }

  function show() { if (!drawn) return; waiting(); var n = LOG.length, d = document.querySelector('#tabs [data-v="e"] .dot'); if (d) { if (n && d.textContent !== String(n)) pop(d); d.hidden = !n; d.textContent = n; } }
  document.addEventListener('keydown', function (e) {
    if (e.target.closest && e.target.closest('input,textarea,select,[contenteditable]')) return;
    if ((e.key === '/' || e.code === 'Slash') && !e.metaKey && !e.ctrlKey && !e.altKey) { e.preventDefault(); T.set('h'); inp.focus(); inp.select(); }
  });
  // The editor's own list has an old page of sample notes; the real ones are in their tab.
  document.addEventListener('click', function (e) { var b = e.target.closest && e.target.closest('[data-page="notes"],[data-sec="notes"]'); if (b) { e.stopImmediatePropagation(); e.preventDefault(); document.getElementById('nav').classList.remove('on'); document.getElementById('dim').classList.remove('on'); T.set('n'); } }, true);
  addEventListener('waqar:notes', show);
  addEventListener('waqar:tab', function (e) {
    if (e.detail === 'h') { show(); return; }
    // On a computer the tools are beside the phone, so they are open from the start.
    if (e.detail === 'e' && drawn && innerWidth >= 1000 && !edm()) { setM(1); pageR(); }
  });
  var tries = 0; (function wait() {
    if (!ready()) { if (++tries < 600) setTimeout(wait, 50); return; }
    build(); draw(); drawn = true; show();
    // The cards rise the first time only.
    var seen = function () { if (T.now === 'h') setTimeout(function () { home.classList.add('seen'); }, 900); }; seen(); addEventListener('waqar:tab', seen);
    var core = window.bar; window.bar = function () { var r = core.apply(this, arguments); show(); return r; };
    addEventListener('waqar:server', show);
    if (T.now === 'e' && innerWidth >= 1000) { setM(1); pageR(); }
  })();
})();
