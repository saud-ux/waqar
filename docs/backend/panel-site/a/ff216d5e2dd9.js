(function () {
  var top = document.querySelector('header.top');
  if (!top || document.getElementById('nts')) return;
  var PEN = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 20h4L19 9l-4-4L4 16v4zM13.5 6.5l4 4"/></svg>';
  var INBOX = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 13l2.5-7.5h11L20 13v5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18z"/><path d="M4 13h4.5l1.2 2.2h4.6l1.2-2.2H20"/></svg>';
  var BOOK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 6.5C10 5 7 4.5 4 5v13c3-.5 6 0 8 1.5 2-1.5 5-2 8-1.5V5c-3-.5-6 0-8 1.5z"/><path d="M12 6.5v13"/></svg>';
  var SPARK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M11 4l1.8 5.2L18 11l-5.2 1.8L11 18l-1.8-5.2L4 11l5.2-1.8zM18.5 15.5l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8z"/></svg>';
  var LEAF = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="4" y="4" width="16" height="16" rx="4"/><path d="M8 14c1.5-4 6.5-4 8 0M12 8.5v0"/></svg>';
  // D267: five tabs. Each page but the editor is a frame, made when it is first opened.
  var TABS = { a: ['/assistant/', 'المساعد', '#assistant'], s: ['/names/', 'أسماء الله الحسنى', '#names'], n: ['/notes/', 'الملاحظات وبطاقات المشاركة', '#notes'], t: ['/tajweed-notes/', 'مراجعة التجويد', '#tajweed'] };
  var ORDER = ['e', 'a', 's', 'n', 't'];
  var st = document.createElement('style');
  st.textContent = '.top .seg{grid-template-columns:repeat(5,1fr);width:620px;max-width:100%}body .seg .k,body.nts .seg .k{width:calc((100% - 6px)/5);transform:translateX(calc(var(--tab,0)*-100%))}' +
    '#nts iframe[hidden]{display:none}@media(max-width:699px){.seg button{font-size:13.5px;gap:4px;padding-left:2px;padding-right:2px}.seg button svg{display:none}}';
  document.head.appendChild(st);
  var seg = document.createElement('div');
  seg.className = 'seg'; seg.setAttribute('role', 'tablist'); seg.setAttribute('aria-label', 'اللوحة');
  seg.innerHTML = '<span class="k" aria-hidden="true"></span>' +
    '<button type="button" class="on" data-v="e" role="tab" aria-selected="true">' + PEN + 'التعديل</button>' +
    '<button type="button" data-v="a" role="tab" aria-selected="false">' + SPARK + 'المساعد</button>' +
    '<button type="button" data-v="s" role="tab" aria-selected="false">' + LEAF + 'الأسماء</button>' +
    '<button type="button" data-v="n" role="tab" aria-selected="false">' + INBOX + 'الملاحظات<span class="dot" hidden></span></button>' +
    '<button type="button" data-v="t" role="tab" aria-selected="false">' + BOOK + 'التجويد<span class="dot" hidden></span></button>';
  top.insertBefore(seg, top.firstChild);
  var box = document.createElement('section');
  box.id = 'nts'; box.setAttribute('aria-label', 'الملاحظات وبطاقات المشاركة');
  document.body.appendChild(box);
  var frames = {};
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
    if (v !== 'e') load(v);
    document.body.classList.toggle('nts', v !== 'e');
    seg.style.setProperty('--tab', ORDER.indexOf(v));
    Object.keys(frames).forEach(function (k) { frames[k].hidden = k !== v; });
    seg.querySelectorAll('button').forEach(function (b) { var s = b.dataset.v === v; b.classList.toggle('on', s); b.setAttribute('aria-selected', String(s)); });
    requestAnimationFrame(place);
    if (frames[v]) setTimeout(function () { try { frames[v].contentWindow.dispatchEvent(new Event('resize')); } catch (e) {} }, 600);
    var want = v === 'e' ? '' : TABS[v][2];
    if (location.hash !== want) history.replaceState(null, '', location.pathname + location.search + want);
  }
  seg.addEventListener('click', function (e) { var b = e.target.closest('button'); if (b) set(b.dataset.v); });
  addEventListener('message', function (e) {
    if (e.origin !== location.origin || !e.data) return;
    if (typeof e.data.waqarGo === 'string' && ORDER.indexOf(e.data.waqarGo) >= 0) { set(e.data.waqarGo); return; }
    var n = typeof e.data.waqarNotes === 'number' ? e.data.waqarNotes : typeof e.data.waqarTajweed === 'number' ? e.data.waqarTajweed : null;
    if (n === null) return;
    var d = seg.querySelector('[data-v="' + (typeof e.data.waqarNotes === 'number' ? 'n' : 't') + '"] .dot');
    d.hidden = !(n > 0); d.textContent = n > 99 ? '99+' : String(n);
  });
  function fromHash() { return ORDER.find(function (v) { return TABS[v] && TABS[v][2] === location.hash; }) || 'e'; }
  addEventListener('hashchange', function () { set(fromHash()); });
  if (fromHash() !== 'e') set(fromHash());
  // These two count what is new for their tabs.
  else setTimeout(function () { ['n', 't'].forEach(function (v) { if (!frames[v]) { load(v); frames[v].hidden = true; } }); }, 2500);
})();
