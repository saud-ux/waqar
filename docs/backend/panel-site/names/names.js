/* D267: the page «الأسماء». It edits two things: the list of the names (a file) and the row `names_of_allah` (how their
   pages look and when they show). Both are drafts on this device until «انشر». Verses are chosen from the mushaf and
   their words are never typed; everything religious is what the owner pastes. */
(function () {
  'use strict';
  const P = WaqarPanel, R = WaqarRules, W = WaqarWords, KEEP = 'waqar-names', $ = (id) => document.getElementById(id);
  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };
  const CHEV = '<svg class="chev" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 6l-6 6 6 6"/></svg>';
  const PARTS = { strip: 'شريط الأسماء فوق', date: 'متى يكون اسم اليوم', meaning: 'المعنى تحت الاسم', verse: 'الآيات', tafsir: 'الشرح', read: 'زر «اقرأ في المصحف»', reminder: 'التذكير', share: 'المشاركة', search: 'البحث', all: 'زر «الكل»', brand: 'خيار الشعار في البطاقة' };
  const CARD = { ayah: 'الآية', tafsir: 'الشرح', both: 'الآية والشرح', none: 'الاسم بس' };
  const WORDS = ['اسم اليوم', 'الكل', 'في القرآن', 'الدليل من السنة', 'الشرح', 'اقرأ في المصحف', 'ذكّرني باسم اليوم', 'ابحث عن اسم', 'اضغط على الاسم لقراءة آيته وشرحها'];
  let S = null, pub = null, data = null, mushaf = null, base = null, filter = 'all', query = '', undo = [], open = null, leave = null;

  const same = (a, b) => JSON.stringify(P.sorted(a)) === JSON.stringify(P.sorted(b));
  const changed = () => !same(S, pub);
  const dayNumber = (d) => Math.floor(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 864e5), parseDay = (t) => { const [y, m, d] = t.split('-').map(Number); return Math.floor(Date.UTC(y, m - 1, d) / 864e5); };
  const DATE = new Intl.DateTimeFormat('ar-SA-u-nu-latn-ca-islamic-umalqura', { weekday: 'long', day: 'numeric', month: 'long' });
  const shown = () => S.list.names.filter((n) => !n.hidden && (n.name || '').trim());
  /** How many days from today until the name's day, by the same count as the apps. */
  function until(name) {
    const all = shown(), at = all.indexOf(name); if (at < 0) return null;
    const first = Math.max(0, all.findIndex((n) => n.id === S.list.firstName)), now = (((dayNumber(new Date()) - parseDay(S.list.firstDay) + first) % all.length) + all.length) % all.length;
    return (at - now + all.length) % all.length;
  }
  const when = (d) => (d === null ? 'مخفي' : d === 0 ? 'اسم اليوم' : d === 1 ? 'بكرة' : DATE.format(new Date(Date.now() + d * 864e5)));
  const photo = (n) => (n.image ? (URLS[n.image] || P.FILES + n.image) : /^waqar_name_\d+$/.test(n.photo || '') ? `t/${n.id}.webp` : '');
  const URLS = {}, BLOBS = {};
  const bg = (e, n) => { const src = photo(n); if (src) e.style.backgroundImage = `url("${src}")`; return e; };
  const lacks = (n) => (!(n.verses || []).length && !(n.hadith || '').trim() ? 'بلا دليل' : (n.verses || []).some((v) => !(v.tafsir || '').trim()) ? 'آية بلا شرح' : !photo(n) ? 'بلا صورة' : '');
  let tt; const toast = (t) => { const e = $('toast'); e.textContent = t; e.classList.add('on'); clearTimeout(tt); tt = setTimeout(() => e.classList.remove('on'), 2600); };

  /* ---------- opening and keeping ---------- */
  function gate(title, text, label, act) { $('bar').hidden = true; const g = el('div', 'gate'), b = el('button', 'btn main', label); b.onclick = act; g.append(el('h1', '', title), el('p', '', text), b); $('main').replaceChildren(g); }
  async function start() {
    $('main').replaceChildren(el('p', 'hint', 'يفتح الأسماء…'));
    try {
      const [d, rows] = await Promise.all([P.data(), P.rows()]); data = d; base = rows;
      pub = { list: await P.names(rows), row: P.copy(rows.names_of_allah) || {} }; S = P.copy(pub);
      try {
        const k = JSON.parse(localStorage.getItem(KEEP) || 'null');
        if (k && same(k.base, rows.names_of_allah || null)) { S = k.S; if (changed()) toast('رجّعت لك التعديلات اللي ما نشرتها'); }
      } catch { /* a broken copy is no copy */ }
      const face = new FontFace('arefRuqaa', 'url(f/arefRuqaa.woff2)'); face.load().then((f) => document.fonts.add(f)).catch(() => {});
      home();
    } catch (e) { gate('ما انفتحت الأسماء', e instanceof P.Say ? e.message : 'صار خطأ. حدّث الصفحة وجرّب.', 'جرّب مرة ثانية', start); if (!(e instanceof P.Say)) console.error(e); }
  }
  /** One change: what was before is kept for «تراجع», and the draft is kept on the device. */
  function edit(change, group) {
    const last = undo[undo.length - 1];
    if (!group || !last || last.group !== group) { undo.push({ group, S: JSON.stringify(S) }); if (undo.length > 40) undo.shift(); }
    change(); keep(); bar();
  }
  const keep = () => { try { if (changed()) localStorage.setItem(KEEP, JSON.stringify({ base: base.names_of_allah || null, S })); else localStorage.removeItem(KEEP); } catch { /* full */ } };
  function bar() { $('bar').hidden = !changed() && !undo.length; $('undo').hidden = !undo.length; $('review').disabled = !changed(); }

  /* ---------- the list ---------- */
  function toggle(title, sub, on, act) { const l = el('label', 'row'), t = el('span', '', title), i = el('input', 'sw'); if (sub) t.append(el('small', '', sub)); i.type = 'checkbox'; i.checked = on; i.setAttribute('role', 'switch'); i.onchange = () => act(i.checked, i); l.append(t, i); return l; }
  const link = (title, sub, act) => { const b = el('button', 'row'), t = el('span', '', title); b.type = 'button'; if (sub) t.append(el('small', '', sub)); b.append(t); b.insertAdjacentHTML('beforeend', CHEV); b.onclick = act; return b; };
  function home() {
    const m = $('main'), now = shown().find((n) => until(n) === 0), set = el('div', 'group');
    m.replaceChildren();
    if (now) { const t = el('button', 'today'), x = el('span'); t.type = 'button'; x.append(el('small', '', 'اسم اليوم'), el('b', '', now.name), el('small', '', `${shown().length} اسم، اسم كل يوم`)); t.append(bg(el('span', 'ph'), now), x); t.onclick = () => name(now.id); m.append(t); }
    set.append(
      toggle('ظاهرة لكل الناس', S.row.visible === true ? 'تطلع في نسخة المتجر' : 'ما تطلع إلا في نسختك التجريبية', S.row.visible === true, (on) => { edit(() => { S.row.visible = on; }); home(); }),
      toggle('في الرئيسية', 'جنب أذكار الصباح والختمة', S.row.home !== false, (on) => edit(() => { if (on) delete S.row.home; else S.row.home = false; })),
      link('شكل الصفحة والتذكير', 'الخط والأحجام، والأجزاء اللي تظهر، ووقت التذكير', look));
    m.append(set);
    if (S.row.visible === true && pub.row.visible !== true) set.before(el('p', 'care', 'بعد النشر تظهر لكل الناس. تأكد إن الشيخ راجع القائمة.'));
    const tools = el('div', 'tools'), f = el('input', 'find'), chips = el('div', 'chips'), list = el('div', 'group names'); f.type = 'search'; f.placeholder = 'ابحث عن اسم'; f.setAttribute('aria-label', 'ابحث عن اسم'); f.value = query; f.oninput = () => { query = f.value; fill(list); };
    const lack = S.list.names.filter((n) => !n.hidden && lacks(n)).length, hid = S.list.names.filter((n) => n.hidden).length;
    [['all', 'بالترتيب'], ['lack', `ناقصة (${lack})`], ['hidden', `مخفية (${hid})`]].forEach(([k, t]) => { if (k === 'hidden' && !hid) return; const c = el('button', 'chip', t); c.type = 'button'; c.setAttribute('aria-pressed', filter === k); c.onclick = () => { filter = k; chips.querySelectorAll('.chip').forEach((x) => x.setAttribute('aria-pressed', x === c)); fill(list); }; chips.append(c); });
    tools.append(f, chips); m.append(tools, list); fill(list);
    const add = el('button', 'btn wide', 'أضف اسم'); add.type = 'button'; add.onclick = () => { const id = Math.max(0, ...S.list.names.map((n) => n.id)) + 1; edit(() => S.list.names.push({ id, name: '', verses: [], tint: '#0d1a15', veil: 0.3, hidden: true })); name(id); };
    m.append(add); bar();
  }
  const bare = (t) => t.replace(/[\u064b-\u065f\u0670\u0640]/g, '').replace(/[أإآ]/g, 'ا').trim();
  function fill(list) {
    const q = bare(query); list.replaceChildren();
    const start = shown().find((n) => until(n) === 0), all = S.list.names, i = Math.max(0, all.indexOf(start)), turn = [...all.slice(i), ...all.slice(0, i)];
    turn.filter((n) => (filter === 'all' || (filter === 'lack' ? !n.hidden && lacks(n) : n.hidden)) && (!q || bare(n.name || '').includes(q))).forEach((n) => {
      const b = el('button', 'row name' + (n.hidden ? ' off' : '')), t = el('span'), why = lacks(n); b.type = 'button';
      t.append(el('b', '', n.name || 'اسم جديد'), el('small', '', when(until(n)))); const ph = el('span', 'ph'); b.append(ph, t); lazy(ph, n); if (why) b.append(el('span', 'tag', why)); b.insertAdjacentHTML('beforeend', CHEV); b.onclick = () => name(n.id); list.append(b);
    });
    if (!list.children.length) list.append(el('p', 'row', filter === 'lack' && !q ? 'ما فيه شي ناقص' : 'ما فيه اسم بهذا البحث'));
  }
  const eye = 'IntersectionObserver' in window ? new IntersectionObserver((es) => es.forEach((e) => { if (e.isIntersecting) { eye.unobserve(e.target); bg(e.target, e.target.n); } }), { rootMargin: '400px' }) : null;
  function lazy(e, n) { e.n = n; if (eye) eye.observe(e); else bg(e, n); }

  /* ---------- the sheet ---------- */
  const dlg = $('dlg');
  function sheet(title, build, away) { leave = away || null; $('x').textContent = away ? 'إلغاء' : 'تم'; open = () => { $('dt').textContent = title(); $('body').replaceChildren(); build($('body')); }; open(); if (!dlg.open) { dlg.showModal(); document.body.classList.add('sheet'); dlg.querySelector('.db').scrollTop = 0; } }
  $('x').onclick = () => (leave ? leave() : dlg.close());
  // The phone's own back or Esc on a page inside a page goes one step, as the button does.
  dlg.addEventListener('cancel', (e) => { if (leave) { e.preventDefault(); leave(); } });
  dlg.addEventListener('close', () => { document.body.classList.remove('sheet'); open = null; home(); });
  function field(label, value, act, { area, max, dir, type } = {}) { const l = el('label', 'f', label), i = el(area ? 'textarea' : 'input'); if (type) i.type = type; i.value = value || ''; if (max) i.maxLength = max; if (dir) i.dir = dir; i.oninput = () => act(i.value); l.append(i); return l; }
  function range(label, value, min, max, stepBy, act) { const say = el('span', '', `${label}: ${Math.round(value * 100)}%`), l = el('label', 'f'), i = el('input'); i.type = 'range'; i.min = min; i.max = max; i.step = stepBy; i.value = value; i.oninput = () => { say.textContent = `${label}: ${Math.round(i.value * 100)}%`; act(+i.value); }; l.append(say, i); return l; }
  const put = (o, k, v) => { if (v === undefined || v === '' || (typeof v === 'string' && !v.trim())) delete o[k]; else o[k] = v; };

  /** The page of the name as a small phone. */
  function phone(n) {
    const p = el('div', 'phone'), v = el('div', 'veil'), t = el('div', 't'), b = el('b', '', n.name || '—'), m = el('span'), size = (S.row.name_size || 1) * 44;
    p.append(bg(el('div', 'ph'), n), v, t); t.append(b, m);
    p.draw = () => {
      b.textContent = n.name || '—'; m.textContent = (S.row.show || {}).meaning === false ? '' : n.meaning || ''; m.style.fontSize = 12 * (S.row.text_size || 1) + 'px'; b.style.fontSize = (S.row.name_size || 1) * 44 + 'px';
      const veil = n.veil ?? 0.3; v.style.background = `linear-gradient(rgba(8,14,11,${Math.min(0.9, veil + 0.12)}), rgba(8,14,11,${veil}) 40%, ${n.tint || '#0d1a15'})`; p.style.background = n.tint || '#0d1a15';
      font(b, S.row.font || 'arefRuqaa');
    };
    b.style.fontSize = size + 'px'; p.draw(); return p;
  }
  const FONTS = {};
  function font(e, id) { if (id === 'system') { e.style.fontFamily = 'system-ui'; return; } e.style.fontFamily = `${id}, var(--text)`; FONTS[id] = FONTS[id] || new FontFace(id, `url(f/${id}.woff2)`).load().then((f) => document.fonts.add(f)).catch(() => {}); }

  function name(id) {
    P.verses().then((v) => { const first = !mushaf; mushaf = v; if (first && open) open(); }).catch(() => toast('ما اكتمل تحميل المصحف. افتح الاسم مرة ثانية'));
    const get = () => S.list.names.find((n) => n.id === id);
    sheet(() => (get() || {}).name || 'اسم جديد', (b) => {
      const n = get(); if (!n) return dlg.close();
      const ph = phone(n), d = until(n), set = (k, group) => (v) => { edit(() => put(n, k, v), group || `${id}.${k}`); ph.draw(); };
      b.append(ph);
      const two = el('div', 'two'), pick = el('label', 'btn', photo(n) ? 'غيّر الصورة' : 'أضف صورة'), file = el('input'), now = el('button', 'btn', 'خله اسم اليوم'); file.type = 'file'; file.accept = 'image/*'; file.hidden = true; file.onchange = () => file.files[0] && crop(n, file.files[0]); pick.append(file);
      now.type = 'button'; now.disabled = d === 0 || d === null; now.onclick = () => { const t = new Date(); edit(() => { S.list.firstName = id; S.list.firstDay = `${t.getFullYear()}-${String(t.getMonth() + 1).padStart(2, '0')}-${String(t.getDate()).padStart(2, '0')}`; }); toast('صار اسم اليوم، واللي بعده يكمّلون بالترتيب'); open(); };
      two.append(pick, now); b.append(two, el('p', 'hint', d === null ? 'مخفي، ما يطلع لأحد' : `يومه: ${when(d)}`), range('تعتيم الصورة', n.veil ?? 0.3, 0, 0.9, 0.02, (v) => { edit(() => { n.veil = v; }, id + '.veil'); ph.draw(); }));
      b.append(el('h3', '', 'الاسم ومعناه'), field('الاسم', n.name, (v) => { edit(() => { n.name = v; }, id + '.name'); ph.draw(); $('dt').textContent = v || 'اسم جديد'; }, { max: 60 }), field('المعنى القصير، تحت الاسم', n.meaning, set('meaning'), { area: 1, max: 300 }));
      const src = !!n.meaningSurah; b.append(src ? el('p', 'hint', `مصدر المعنى: ${S.list.tafsirName}، ${ref(n.meaningSurah, n.meaningAyah)}`) : field('مصدر المعنى', n.meaningSource, set('meaningSource'), { max: 160 }));
      if (src) { const x = el('button', 'btn', 'اكتب مصدر ثاني'); x.type = 'button'; x.onclick = () => { edit(() => { delete n.meaningSurah; delete n.meaningAyah; }); open(); }; b.append(x); }
      b.append(el('h3', '', 'الآيات وشرحها')); (n.verses || []).forEach((v, i) => b.append(verse(n, v, i)));
      const add = el('button', 'btn wide', 'أضف آية'); add.type = 'button'; add.onclick = () => { edit(() => { (n.verses = n.verses || []).push({ surah: 1, ayah: 1, tafsir: '' }); }); open(); }; b.append(add);
      b.append(el('h3', '', 'الدليل من السنة'), el('p', 'hint', 'انسخ النص والمصدر من الشيخ مثل ما هم.'), field('نص الحديث', n.hadith, set('hadith'), { area: 1, max: 1500 }), field('مصدره', n.hadithSource, set('hadithSource'), { max: 200 }));
      b.append(el('h3', '', 'الترتيب والظهور')); const g = el('div', 'group'); g.append(toggle('ظاهر', 'المخفي ما يطلع في القائمة ولا يكون اسم اليوم', !n.hidden, (on, i) => { if (!on && shown().length <= 2) { i.checked = true; return toast('لازم يبقى اسمين على الأقل'); } edit(() => { if (on) delete n.hidden; else n.hidden = true; }); open(); })); b.append(g);
      const mv = el('div', 'two'), at = S.list.names.indexOf(n); [['قدّمه يوم', -1], ['أخّره يوم', 1]].forEach(([t, by]) => { const m = el('button', 'btn', t); m.type = 'button'; m.disabled = at + by < 0 || at + by >= S.list.names.length; m.onclick = () => { edit(() => { const l = S.list.names, i = l.indexOf(n); l.splice(i + by, 0, l.splice(i, 1)[0]); }); open(); }; mv.append(m); }); b.append(mv);
      if (!n.photo) { const x = el('button', 'btn bad wide', 'احذف الاسم'); x.type = 'button'; let sure = 0; x.onclick = () => { if (!sure++) { x.textContent = 'اضغط مرة ثانية للحذف'; return; } edit(() => { S.list.names.splice(S.list.names.indexOf(n), 1); if (S.list.firstName === id) S.list.firstName = S.list.names[0].id; }); dlg.close(); }; b.append(x); }
    });
  }
  const ref = (s, a) => `سورة ${W.plain(data.surahs[s - 1] || '')}، الآية ${a}`;
  function verse(n, v, i) {
    const c = el('div', 'v'), pick = el('div', 'pick'), s = el('select'), a = el('input'), ay = el('p', 'ay'), key = `${n.id}.v${i}`;
    s.setAttribute('aria-label', 'السورة'); a.setAttribute('aria-label', 'رقم الآية'); data.surahs.forEach((t, k) => { const o = el('option', '', `${k + 1}. ${W.plain(t)}`); o.value = k + 1; s.append(o); }); s.value = v.surah; a.type = 'number'; a.inputMode = 'numeric'; a.min = 1; a.value = v.ayah;
    const draw = () => { a.max = data.ayahs[v.surah - 1]; ay.textContent = mushaf ? mushaf[v.surah - 1][v.ayah - 1] || '' : 'لحظة، يفتح المصحف…'; }, moved = () => { if (v.tafsir) toast('غيّرت الآية، فتأكد إن الشرح لها'); };
    s.onchange = () => { edit(() => { v.surah = +s.value; v.ayah = Math.min(v.ayah, data.ayahs[v.surah - 1]); a.value = v.ayah; }); draw(); moved(); };
    a.onchange = () => { edit(() => { v.ayah = Math.max(1, Math.min(data.ayahs[v.surah - 1], Math.round(+a.value) || 1)); a.value = v.ayah; }); draw(); moved(); };
    const x = el('button', 'btn bad', 'شيل الآية'); x.type = 'button'; x.onclick = () => { edit(() => n.verses.splice(i, 1)); open(); };
    pick.append(s, a); c.append(pick, ay, field(`الشرح، من ${S.list.tafsirName}`, v.tafsir, (t) => edit(() => { v.tafsir = t; }, key), { area: 1, max: 4000 }), x); draw(); return c;
  }

  /* ---------- a photo ---------- */
  async function crop(n, f) {
    let img; try { img = await createImageBitmap(f); } catch { return toast('ما قدرت أفتح الصورة. جرّب صورة ثانية'); }
    if (img.width < 600 || img.height < 940) toast('الصورة صغيرة، وممكن تطلع مو واضحة');
    // The whole width or the whole height is used; what is left to choose is which part of the longer side.
    const shape = 1290 / 2027, wide = img.width / img.height > shape, cw = wide ? img.height * shape : img.width, ch = wide ? img.height : img.width / shape, H = Math.min(2027, Math.round(ch)), Wd = Math.round(H * shape);
    let at = 0.5; const src = URL.createObjectURL(f), back = () => { URL.revokeObjectURL(src); name(n.id); };
    sheet(() => 'مكان الصورة', (b) => {
      const p = el('div', 'phone'), i = el('div', 'ph'), t = el('div', 't'), name = el('b', '', n.name || ''); i.style.backgroundImage = `url("${src}")`; font(name, S.row.font || 'arefRuqaa'); name.style.fontSize = '44px'; t.append(name); p.append(i, t); p.style.width = 'min(280px, 72vw)';
      const draw = () => { i.style.backgroundPosition = wide ? `${at * 100}% 50%` : `50% ${at * 100}%`; }; draw();
      const r = el('input'); r.type = 'range'; r.min = 0; r.max = 1; r.step = 0.01; r.value = at; r.setAttribute('aria-label', 'حرّك الصورة'); if (wide) r.dir = 'ltr'; r.oninput = () => { at = +r.value; draw(); };
      const ok = el('button', 'btn main wide', 'استخدمها'); ok.type = 'button';
      ok.onclick = async () => {
        ok.disabled = true; const c = document.createElement('canvas'); c.width = Wd; c.height = H; const x = c.getContext('2d', { willReadFrequently: true });
        x.drawImage(img, wide ? (img.width - cw) * at : 0, wide ? 0 : (img.height - ch) * at, cw, ch, 0, 0, Wd, H);
        const tint = under(x, Wd, H), blob = await new Promise((k) => c.toBlob(k, 'image/jpeg', 0.88)), key = 'names/new-' + Date.now().toString(36); BLOBS[key] = blob; URLS[key] = URL.createObjectURL(blob);
        // It goes up when publishing; until then it is only on this page.
        edit(() => { n.image = key; n.tint = tint; if (n.veil === undefined) n.veil = 0.3; }); back();
      };
      b.append(p, el('p', 'hint', wide ? 'حرّكها يمين ويسار' : 'حرّكها فوق وتحت'), r, ok);
    }, back);
  }
  /** The colour under the photo: its own last lines, dark enough for light words. */
  function under(x, w, h) { const d = x.getImageData(0, Math.floor(h * 0.94), w, Math.max(1, Math.floor(h * 0.06))).data; let s = [0, 0, 0], n = 0; for (let i = 0; i < d.length; i += 64) { s[0] += d[i]; s[1] += d[i + 1]; s[2] += d[i + 2]; n++; } s = s.map((v) => v / n); const k = Math.min(1, 34 / Math.max(1, ...s)); return '#' + s.map((v) => Math.round(v * k).toString(16).padStart(2, '0')).join(''); }

  /* ---------- how the pages look ---------- */
  function look() {
    sheet(() => 'شكل الصفحة والتذكير', (b) => {
      const n = shown().find((x) => until(x) === 0) || S.list.names[0], ph = phone(n), r = S.row, set = (k, v, own) => { edit(() => { if (v === own) delete r[k]; else r[k] = v; }, 'row.' + k); ph.draw(); }; b.append(ph);
      const l = el('label', 'f', 'خط الاسم'), s = el('select'); data.fonts.forEach((f) => { const o = el('option', '', f.name); o.value = f.id; s.append(o); }); s.value = r.font || 'arefRuqaa'; s.onchange = () => set('font', s.value, 'arefRuqaa'); l.append(s);
      b.append(l, range('حجم الاسم', r.name_size || 1, 0.6, 1.5, 0.05, (v) => set('name_size', v, 1)), range('حجم الكلام', r.text_size || 1, 0.6, 1.5, 0.05, (v) => set('text_size', v, 1)));
      b.append(el('h3', '', 'وش يظهر في الصفحة')); const g = el('div', 'group'); Object.keys(PARTS).forEach((k) => g.append(toggle(PARTS[k], '', (r.show || {})[k] !== false, (on) => { edit(() => { const o = { ...(r.show || {}) }; if (on) delete o[k]; else o[k] = false; if (Object.keys(o).length) r.show = o; else delete r.show; }); ph.draw(); }))); b.append(g);
      b.append(el('h3', '', 'بطاقة المشاركة')); const c = el('div', 'group'), texts = () => (r.card && r.card.texts) || Object.keys(CARD); Object.keys(CARD).forEach((k) => c.append(toggle(CARD[k], '', texts().includes(k), (on, i) => { const t = Object.keys(CARD).filter((x) => (x === k ? on : texts().includes(x))); if (!t.length) { i.checked = true; return toast('لازم يبقى خيار واحد'); } edit(() => { const o = { ...(r.card || {}) }; if (t.length === 4) delete o.texts; else o.texts = t; if (o.first && !t.includes(o.first)) delete o.first; if (Object.keys(o).length) r.card = o; else delete r.card; }); open(); }))); b.append(c);
      const fl = el('label', 'f', 'أول خيار يطلع'), fs = el('select'); texts().forEach((k) => { const o = el('option', '', CARD[k]); o.value = k; fs.append(o); }); fs.value = (r.card || {}).first || texts()[0]; fs.onchange = () => edit(() => { r.card = { ...(r.card || {}), first: fs.value }; }); fl.append(fs); b.append(fl);
      b.append(el('h3', '', 'التذكير اليومي')); const rem = (k) => (v) => edit(() => { const o = { ...(r.reminder || {}) }; put(o, k, v); if (Object.keys(o).length) r.reminder = o; else delete r.reminder; }, 'rem.' + k); b.append(field('الوقت', (r.reminder || {}).time || '08:00', rem('time'), { type: 'time' }), field('العنوان، وإذا تركته: اسم اليوم', (r.reminder || {}).title, rem('title'), { max: 60 }), field('الكلام، وإذا تركته: تعرّف على اسم اليوم من أسماء الله الحسنى.', (r.reminder || {}).body, rem('body'), { area: 1, max: 400 }));
      b.append(el('h3', '', 'كلام الصفحة')); WORDS.filter((w) => w in data.words).forEach((w) => b.append(field(w, (r.words || {})[w], (v) => edit(() => { const o = { ...(r.words || {}) }; put(o, w, v.trim() === w ? '' : v); if (Object.keys(o).length) r.words = o; else delete r.words; }, 'w.' + w), { max: 300 })));
      b.append(el('h3', '', 'القائمة'), field('عنوان صفحة كل الأسماء', S.list.title || 'أسماء الله الحسنى', (v) => edit(() => put(S.list, 'title', v), 'title'), { max: 60 }), field('اسم التفسير', S.list.tafsirName, (v) => edit(() => { S.list.tafsirName = v; }, 'tafsirName'), { max: 80 }));
    });
  }

  /* ---------- publishing ---------- */
  function drafts() { const d = {}; if (!same(S.list, pub.list)) d.names_list = S.list; if (!same(S.row, pub.row)) d.names_of_allah = S.row; return d; }
  /** What is not whole yet, said with the name it is in. */
  function wrongs(d) {
    const ctx = { ...data, rows: base }, at = (t) => { const m = /names\[id:(\d+)\]\.?(\w*)/.exec(t); if (!m) return 'فيه شي ناقص في القائمة'; const n = S.list.names.find((x) => x.id === +m[1]) || {}; return `«${n.name || 'الاسم الجديد'}»: ${{ hadithSource: 'اكتب مصدر الحديث', image: 'يحتاج صورة', name: 'اكتب الاسم' }[m[2]] || 'فيه شي ناقص أو أطول من اللازم'}`; };
    return [...new Set([...(d.names_list ? R.check('names_list', d.names_list, ctx).map(at) : []), ...(d.names_of_allah ? R.check('names_of_allah', d.names_of_allah, ctx).map(() => 'فيه شي في شكل الصفحة ما ينفع') : [])])];
  }
  function review() {
    sheet(() => 'قبل ما تنشر', (b) => {
      const d = drafts(), bad = wrongs(d); bad.forEach((t) => b.append(el('p', 'wrong', t)));
      if (d.names_list) b.append(el('p', 'care', 'فيها نص شرعي. راجعه حرف حرف.'));
      if (S.row.visible === true && pub.row.visible !== true) b.append(el('p', 'care', 'بعد النشر تظهر أسماء الله الحسنى لكل الناس.'));
      Object.keys(d).forEach((k) => { const g = el('div', 'group'), l = el('ul', 'lines'), all = W.lines(k, k === 'names_list' ? pub.list : base.names_of_allah || undefined, d[k], data); g.append(el('p', 'row', k === 'names_list' ? 'الأسماء' : 'الشكل والظهور')); all.slice(0, 40).forEach((x) => { const li = el('li'); if (x.what) li.append(el('small', '', x.what)); if (x.from.text !== 'ما فيه') li.append(el('span', 'old' + (x.from.quiet ? ' quiet' : ''), x.from.text), el('i', '', '←')); li.append(el('span', 'new', x.gone ? 'انحذف' : x.to.text)); l.append(li); }); g.append(l); b.append(g); });
      const go = el('button', 'btn main wide', 'انشر'); go.type = 'button'; go.disabled = bad.length > 0 || !Object.keys(d).length; go.onclick = () => publish(go); b.append(go);
    });
  }
  async function publish(go) {
    go.disabled = true; go.textContent = 'ينشر…'; $('body').querySelectorAll('.wrong').forEach((x) => x.remove());
    try {
      for (const n of S.list.names) if (n.image && BLOBS[n.image]) { const path = await P.upload('names', BLOBS[n.image], 'jpg'); URLS[path] = URLS[n.image]; n.image = path; }
      const lostPhoto = S.list.names.find((n) => /^names\/new-/.test(n.image || '')); if (lostPhoto) { delete lostPhoto.image; throw new P.Say(`صورة «${lostPhoto.name}» ضاعت لما انقفلت الصفحة. أضفها مرة ثانية`); }
      const rows = await P.publish(drafts(), base); base = rows; pub = { list: P.copy(S.list), row: P.copy(rows.names_of_allah) || {} }; S = P.copy(pub); undo = []; keep(); dlg.close(); toast('انتشر. يتغيّر عند الناس أول ما يفتحون التطبيق');
    } catch (e) {
      go.disabled = false; go.textContent = 'انشر'; const w = el('p', 'wrong', e instanceof P.Say ? e.message : 'ما وصل النشر. جرّب مرة ثانية.');
      if (e.code === 'signin' || e.code === 'owner') { const b = el('button', '', 'افتح «الملاحظات»'); b.onclick = () => P.go('n'); w.append(document.createElement('br'), b); }
      if (e.code === 'stale') { const b = el('button', '', 'اترك تعديلاتي وافتح الجديد'); b.onclick = () => { localStorage.removeItem(KEEP); undo = []; dlg.close(); start(); }; w.append(document.createElement('br'), b); }
      if (!(e instanceof P.Say)) console.error(e); keep(); go.before(w); w.scrollIntoView({ block: 'center' });
    }
  }
  $('review').onclick = review;
  $('undo').onclick = () => { const u = undo.pop(); if (!u) return; S = JSON.parse(u.S); keep(); home(); toast('رجعت خطوة'); };
  start();
})();
