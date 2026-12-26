(function () {
  var top = document.querySelector('header.top');
  if (!top || document.getElementById('nts')) return;
  var PEN = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 20h4L19 9l-4-4L4 16v4zM13.5 6.5l4 4"/></svg>';
  var INBOX = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 13l2.5-7.5h11L20 13v5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18z"/><path d="M4 13h4.5l1.2 2.2h4.6l1.2-2.2H20"/></svg>';
  var BOOK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 6.5C10 5 7 4.5 4 5v13c3-.5 6 0 8 1.5 2-1.5 5-2 8-1.5V5c-3-.5-6 0-8 1.5z"/><path d="M12 6.5v13"/></svg>';
  var st = document.createElement('style');
  st.textContent = '.top .seg{grid-template-columns:1fr 1fr 1fr;width:390px}.seg .k{width:calc((100% - 6px)/3)}body.nts .seg .k{transform:translateX(-100%)}body.tjw .seg .k{transform:translateX(-200%)}' +
    '#nts iframe[hidden]{display:none}@media(max-width:699px){.seg button{font-size:14px;gap:5px}}@media(max-width:400px){.seg button svg{display:none}}';
  document.head.appendChild(st);
  var seg = document.createElement('div');
  seg.className = 'seg'; seg.setAttribute('role', 'tablist'); seg.setAttribute('aria-label', 'اللوحة');
  seg.innerHTML = '<span class="k" aria-hidden="true"></span>' +
    '<button type="button" class="on" data-v="e" role="tab" aria-selected="true">' + PEN + 'التعديل</button>' +
    '<button type="button" data-v="n" role="tab" aria-selected="false">' + INBOX + 'الملاحظات<span class="dot" hidden></span></button>' +
    '<button type="button" data-v="t" role="tab" aria-selected="false">' + BOOK + 'التجويد<span class="dot" hidden></span></button>';
  top.insertBefore(seg, top.firstChild);
  var box = document.createElement('section');
  box.id = 'nts'; box.setAttribute('aria-label', 'الملاحظات وبطاقات المشاركة');
  document.body.appendChild(box);
  var frame = null, tframe = null;
  function load() {
    if (frame) return;
    frame = document.createElement('iframe');
    frame.src = '/notes/'; frame.title = 'الملاحظات وبطاقات المشاركة';
    box.appendChild(frame);
  }
  function loadT() {
    if (tframe) return;
    tframe = document.createElement('iframe');
    tframe.src = '/tajweed-notes/'; tframe.title = 'مراجعة التجويد';
    box.appendChild(tframe);
  }
  function place() { document.documentElement.style.setProperty('--th', Math.round(top.getBoundingClientRect().bottom) + 'px'); }
  if (window.ResizeObserver) new ResizeObserver(place).observe(top);
  addEventListener('resize', place); place();
  var HASH = { n: '#notes', t: '#tajweed' };
  function set(v) {
    var on = v !== 'e';
    if (v === 'n') load();
    if (v === 't') loadT();
    document.body.classList.toggle('nts', on);
    document.body.classList.toggle('tjw', v === 't');
    if (frame) frame.hidden = v !== 'n';
    if (tframe) tframe.hidden = v !== 't';
    seg.querySelectorAll('button').forEach(function (b) { var s = b.dataset.v === v; b.classList.toggle('on', s); b.setAttribute('aria-selected', String(s)); });
    requestAnimationFrame(place);
    var f = v === 'n' ? frame : v === 't' ? tframe : null;
    if (f) setTimeout(function () { try { f.contentWindow.dispatchEvent(new Event('resize')); } catch (e) {} }, 600);
    var want = HASH[v] || '';
    if (location.hash !== want) history.replaceState(null, '', location.pathname + location.search + want);
  }
  seg.addEventListener('click', function (e) { var b = e.target.closest('button'); if (b) set(b.dataset.v); });
  addEventListener('message', function (e) {
    if (e.origin !== location.origin || !e.data) return;
    if (e.data.waqarGo === 'n' || e.data.waqarGo === 't') { set(e.data.waqarGo); return; }
    var n = typeof e.data.waqarNotes === 'number' ? e.data.waqarNotes : typeof e.data.waqarTajweed === 'number' ? e.data.waqarTajweed : null;
    if (n === null) return;
    var d = seg.querySelector('[data-v="' + (typeof e.data.waqarNotes === 'number' ? 'n' : 't') + '"] .dot');
    d.hidden = !(n > 0); d.textContent = n > 99 ? '99+' : String(n);
  });
  function fromHash() { return location.hash === '#notes' ? 'n' : location.hash === '#tajweed' ? 't' : 'e'; }
  addEventListener('hashchange', function () { set(fromHash()); });
  if (fromHash() !== 'e') set(fromHash());
  else setTimeout(function () { load(); frame.hidden = true; loadT(); tframe.hidden = true; }, 2500);
})();
