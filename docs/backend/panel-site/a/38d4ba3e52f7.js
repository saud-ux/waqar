/* Waqar panel, the safety layer (Dec 24).
   1. Changes that are not published yet are kept on this device (IndexedDB) and put back when the panel opens again.
   2. «لون وشكل القوائم» and «التفاصيل الصغيرة» have no row in app_config yet: what was «published» of them is kept
      on this device too, so «انحفظ هنا» stays true after the page is closed.
   3. A line under the header when the app's settings could not be read, and a notice in «راجع وانشر» before
      publishing without the owner's sign-in.
   4. «رجّعه» in the review asks for a second tap. */
(function () {
  var LOCAL = ['look', 'fine'], db = null, timer = 0, restored = false, lastLog = 0;
  function ready() { try { return typeof SEC !== 'undefined' && typeof st !== 'undefined' && typeof PUB !== 'undefined' && typeof LOG !== 'undefined' && typeof bar === 'function' && window.waqarLink && document.getElementById('page'); } catch (e) { return false; } }
  function clone(x) { return JSON.parse(JSON.stringify(x)); }
  function redraw() { try { if (OPEN) sheet(true); else pageR(); } catch (e) {} }
  function same(a, b) { return !!a && !!b && Array.isArray(a.items) === Array.isArray(b.items) && (typeof a.v === 'object') === (typeof b.v === 'object'); }

  /* ---------- a small key → value store ---------- */
  function open() {
    return new Promise(function (ok, no) {
      if (db) return ok(db);
      var r; try { r = indexedDB.open('waqar-panel', 1); } catch (e) { return no(e); }
      r.onupgradeneeded = function () { r.result.createObjectStore('kv'); };
      r.onsuccess = function () { db = r.result; ok(db); }; r.onerror = function () { no(r.error); };
    });
  }
  function tx(mode, f) {
    return open().then(function (d) {
      return new Promise(function (ok, no) { var t = d.transaction('kv', mode), q = f(t.objectStore('kv')); t.oncomplete = function () { ok(q && q.result); }; t.onerror = t.onabort = function () { no(t.error); }; });
    });
  }
  var get = function (k) { return tx('readonly', function (s) { return s.get(k); }); };
  var put = function (k, v) { return tx('readwrite', function (s) { return s.put(v, k); }); };
  var del = function (k) { return tx('readwrite', function (s) { return s.delete(k); }); };

  /* ---------- 1. the draft ---------- */
  function save() {
    var ids = {}; LOG.forEach(function (l) { ids[l.id] = 1; });
    var n = LOG.length;
    if (lastLog > 0 && n === 0) keepLocal();          // just published (or everything was put back)
    lastLog = n;
    if (!n) return del('draft').catch(function () {});
    var d = { v: 1, at: Date.now(), log: clone(LOG), st: {} };
    Object.keys(ids).forEach(function (id) { if (st[id]) d.st[id] = clone(st[id]); });
    put('draft', d).catch(function () {
      // too big for this phone (many photos): keep the texts at least
      try { var s = JSON.stringify(d).replace(/"data:[^"]{2000,}"/g, '""'); put('draft', JSON.parse(s)).catch(function () {}); } catch (e) {}
    });
  }
  function queue() { clearTimeout(timer); timer = setTimeout(save, 350); }

  function restore() {
    if (restored) return; restored = true;
    get('draft').then(function (d) {
      if (!d || d.v !== 1 || !Array.isArray(d.log) || !d.log.length || !d.st) return;
      var busy = {}; LOG.forEach(function (l) { busy[l.id] = 1; });
      var back = d.log.filter(function (l) { return l && !busy[l.id] && same(d.st[l.id], st[l.id]); });
      if (!back.length) return;
      var ids = {}; back.forEach(function (l) { ids[l.id] = 1; });
      Object.keys(ids).forEach(function (id) {
        if (JSON.stringify(d.st[id]) === JSON.stringify(PUB[id])) { back = back.filter(function (l) { return l.id !== id; }); return; }   // already published from another place
        st[id] = d.st[id];
      });
      if (!back.length) return queue();
      LOG = back.concat(LOG); lastLog = LOG.length;
      bar(); redraw();
      var n = LOG.length;
      setTimeout(function () { say(n === 1 ? 'رجّعت لك تعديل ما نشرته' : n === 2 ? 'رجّعت لك تعديلين ما نشرتهم' : 'رجّعت لك ' + n + ' تعديلات ما نشرتها'); }, 500);
    }).catch(function () {});
  }

  /* ---------- 2. sections that live on this device only ---------- */
  function keepLocal() {
    var o = { v: 1, pub: {} };
    LOCAL.forEach(function (id) { if (PUB[id] && !window.waqarLink.linked(id)) o.pub[id] = clone(PUB[id]); });
    put('local', o).catch(function () {});
  }
  function loadLocal() {
    return get('local').then(function (o) {
      if (!o || o.v !== 1 || !o.pub) return;
      var any = false;
      LOCAL.forEach(function (id) {
        if (!o.pub[id] || window.waqarLink.linked(id) || !same(o.pub[id], PUB[id])) return;
        if (LOG.some(function (l) { return l.id === id; })) { PUB[id] = clone(o.pub[id]); return; }
        st[id] = clone(o.pub[id]); PUB[id] = clone(o.pub[id]); any = true;
      });
      if (any) redraw();
    }).catch(function () {});
  }

  /* ---------- 3. the line under the header, and the notice before publishing ---------- */
  var line = document.createElement('div');
  line.id = 'wqs'; line.setAttribute('role', 'status'); line.hidden = true;
  line.innerHTML = '<span></span><button type="button">جرّب الحين</button>';
  document.body.appendChild(line);
  line.querySelector('button').addEventListener('click', function () { line.classList.add('try'); setTimeout(function () { line.classList.remove('try'); }, 1500); window.waqarLink.reload(); });
  function status() {
    var off = navigator.onLine === false, bad = window.waqarLink.server === false;
    line.hidden = !(off || bad);
    line.firstChild.textContent = off ? 'ما فيه نت. تعديلاتك محفوظة على هالجهاز لين ترجع' : 'ما قدرت أقرا إعدادات التطبيق، فاللي تشوفه ممكن ما يكون اللي عند الناس';
    notice();
  }
  addEventListener('online', function () { status(); window.waqarLink.reload(); });
  addEventListener('offline', status);

  function notice() {
    var rv = document.getElementById('rvs'), pub = document.getElementById('pub');
    if (!rv || !pub) return;
    var n = document.getElementById('wqn'), goes = LOG.some(function (l) { return window.waqarLink.linked(l.id); });
    var msg = '', btn = '';
    if (rv.classList.contains('on') && goes) {
      if (window.waqarLink.server === false || navigator.onLine === false) msg = 'ما فيه اتصال بإعدادات التطبيق الحين. تعديلاتك محفوظة هنا، وانشرها لما يرجع النت.';
      else if (!window.waqarLink.signedIn()) { msg = 'عشان توصل تعديلاتك للتطبيق لازم تسجّل دخولك أول. تعديلاتك تبقى محفوظة.'; btn = 'سجّل دخولك'; }
    }
    if (!msg) { if (n) n.remove(); return; }
    if (!n) { n = document.createElement('div'); n.id = 'wqn'; n.setAttribute('role', 'alert'); pub.parentNode.insertBefore(n, pub.parentNode.firstChild); }
    if (n.dataset.m === msg) return;      // nothing new to say
    n.dataset.m = msg;
    n.innerHTML = '<p></p>' + (btn ? '<button type="button" data-wq="in">' + btn + '</button>' : '');
    n.firstChild.textContent = msg;
  }
  addEventListener('storage', notice);
  addEventListener('hashchange', function () { setTimeout(notice, 50); });
  addEventListener('click', function (e) {
    var t = e.target.closest && e.target.closest('[data-wq="in"]');
    if (t) { e.preventDefault(); var x = document.getElementById('rvX'); if (x) x.click(); location.hash = '#notes'; return; }
    /* 4. «رجّعه» throws away a whole section's changes: ask once more */
    var r = e.target.closest && e.target.closest('[data-rev]');
    if (r && !r.dataset.sure) {
      e.stopImmediatePropagation(); e.preventDefault();
      r.dataset.sure = '1'; r.dataset.was = r.innerHTML; r.classList.add('sure'); r.textContent = 'متأكد؟ اضغط مرة ثانية';
      setTimeout(function () { if (r.isConnected && r.dataset.sure) { delete r.dataset.sure; r.classList.remove('sure'); r.innerHTML = r.dataset.was; } }, 3500);
    }
  }, true);

  /* ---------- start ---------- */
  var tries = 0; (function wait() {
    if (!ready()) { if (++tries < 600) setTimeout(wait, 100); return; }
    var core = window.bar;
    window.bar = function () { var r = core.apply(this, arguments); queue(); return r; };
    var rv = document.getElementById('rvs');
    if (rv && window.MutationObserver) new MutationObserver(notice).observe(rv, { attributes: true, attributeFilter: ['class'] });
    if (rv) rv.addEventListener('click', function () { setTimeout(notice, 0); });
    addEventListener('waqar:server', function () { status(); loadLocal().then(restore); });
    addEventListener('pagehide', function () { if (timer) { clearTimeout(timer); save(); } });
    document.addEventListener('visibilitychange', function () { if (document.hidden && timer) { clearTimeout(timer); save(); } });
    if (window.waqarLink.server !== null) { status(); loadLocal().then(restore); }
    else setTimeout(function () { loadLocal().then(restore); }, 6000);   // the answer is late: do not wait for it
  })();
})();

/* Motion (Dec 24). The panel redraws a page's inside in one go, so a change of place had no movement at all.
   Here: going into a row's page and back slides, the two tabs cross-fade, a switch travels to its new side,
   and the buttons under the phone come in when they change. Nothing moves with «تقليل الحركة». */
(function () {
  var calm = window.matchMedia && matchMedia('(prefers-reduced-motion:reduce)').matches;
  function ready() { try { return typeof sheet === 'function' && typeof barP === 'function' && typeof st !== 'undefined' && document.getElementById('shb'); } catch (e) { return false; } }
  function where() { try { return { o: OPEN || '', s: SUB ? (SUB.add ? 'new' : String(SUB.i == null ? 'x' : SUB.i)) : '', t: typeof TAB === 'undefined' ? 0 : TAB, e: typeof EL === 'undefined' ? '' : EL, n: typeof ONE === 'undefined' ? '' : ONE }; } catch (e) { return { o: '', s: '', t: 0, e: '', n: '' }; } }
  function play(el, cls) { if (!el) return; el.classList.remove('wq-fwd', 'wq-back', 'wq-fade', 'wq-in'); void el.offsetWidth; el.classList.add(cls); }
  var flip = null;
  if (!calm) document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('#shb .sw');
    flip = b ? { a: b.getAttribute('data-tg'), l: b.getAttribute('aria-label'), was: b.getAttribute('aria-checked') } : null;
  }, true);
  var tries = 0; (function wait() {
    if (!ready()) { if (++tries < 600) setTimeout(wait, 100); return; }
    if (calm) return;
    var core = window.sheet, last = where();   // the place is changed before sheet() is called, so remember the one drawn last
    window.sheet = function (keep) {
      var a = last, r = core.apply(this, arguments), b = where(), box = document.getElementById('shb');
      last = b;
      if (b.o && a.o === b.o) {
        if (a.s !== b.s) { play(box, b.s && !a.s ? 'wq-fwd' : !b.s && a.s ? 'wq-back' : 'wq-fade'); play(document.getElementById('shT'), 'wq-fade'); }
        else if (a.t !== b.t || a.n !== b.n || (a.e !== b.e && !keep)) play(box, 'wq-fade');
      }
      if (flip) {
        var f = flip; flip = null;
        var sw = [].slice.call(document.querySelectorAll('#shb .sw')).filter(function (x) { return x.getAttribute('data-tg') === f.a && x.getAttribute('aria-label') === f.l; })[0];
        if (sw && sw.getAttribute('aria-checked') !== f.was) { sw.classList.add(f.was === 'true' ? 'wq-off' : 'wq-on'); setTimeout(function () { sw.classList.remove('wq-on', 'wq-off'); }, 400); }
      }
      return r;
    };
    var coreB = window.barP, sig = '';
    window.barP = function () {
      var r = coreB.apply(this, arguments), el = document.getElementById('bbr');
      var now = [].map.call(el.children, function (x) { return (x.dataset.bb || '') + (x.className.indexOf(' y') >= 0 ? 'y' : ''); }).join(',');
      if (sig && now !== sig) play(el, 'wq-in');
      sig = now; return r;
    };
  })();
})();
