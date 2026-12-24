(function () {
  var top = document.querySelector('header.top');
  if (!top || document.getElementById('nts')) return;
  var PEN = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 20h4L19 9l-4-4L4 16v4zM13.5 6.5l4 4"/></svg>';
  var INBOX = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 13l2.5-7.5h11L20 13v5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18z"/><path d="M4 13h4.5l1.2 2.2h4.6l1.2-2.2H20"/></svg>';
  var seg = document.createElement('div');
  seg.className = 'seg'; seg.setAttribute('role', 'tablist'); seg.setAttribute('aria-label', 'اللوحة');
  seg.innerHTML = '<span class="k" aria-hidden="true"></span>' +
    '<button type="button" class="on" data-v="e" role="tab" aria-selected="true">' + PEN + 'التعديل</button>' +
    '<button type="button" data-v="n" role="tab" aria-selected="false">' + INBOX + 'الملاحظات<span class="dot" hidden></span></button>';
  top.insertBefore(seg, top.firstChild);
  var box = document.createElement('section');
  box.id = 'nts'; box.setAttribute('aria-label', 'الملاحظات وبطاقات المشاركة');
  document.body.appendChild(box);
  var frame = null;
  function load() {
    if (frame) return;
    frame = document.createElement('iframe');
    frame.src = '/notes/'; frame.title = 'الملاحظات وبطاقات المشاركة';
    box.appendChild(frame);
  }
  function place() { document.documentElement.style.setProperty('--th', Math.round(top.getBoundingClientRect().bottom) + 'px'); }
  if (window.ResizeObserver) new ResizeObserver(place).observe(top);
  addEventListener('resize', place); place();
  function set(v) {
    var on = v === 'n';
    if (on) load();
    document.body.classList.toggle('nts', on);
    seg.querySelectorAll('button').forEach(function (b) { var s = b.dataset.v === v; b.classList.toggle('on', s); b.setAttribute('aria-selected', String(s)); });
    requestAnimationFrame(place);
    if (on && frame) setTimeout(function () { try { frame.contentWindow.dispatchEvent(new Event('resize')); } catch (e) {} }, 600);
    var has = location.hash === '#notes';
    if (on && !has) history.replaceState(null, '', location.pathname + location.search + '#notes');
    if (!on && has) history.replaceState(null, '', location.pathname + location.search);
  }
  seg.addEventListener('click', function (e) { var b = e.target.closest('button'); if (b) set(b.dataset.v); });
  addEventListener('message', function (e) {
    if (e.origin !== location.origin || !e.data || typeof e.data.waqarNotes !== 'number') return;
    var d = seg.querySelector('.dot'), n = e.data.waqarNotes;
    d.hidden = !(n > 0); d.textContent = n > 99 ? '99+' : String(n);
  });
  addEventListener('hashchange', function () { set(location.hash === '#notes' ? 'n' : 'e'); });
  if (location.hash === '#notes') set('n');
  else setTimeout(load, 2500);
})();
