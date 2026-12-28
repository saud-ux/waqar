/* D267: what the pages «المساعد» and «الأسماء» share: the owner's sign-in (made in «الملاحظات» and kept on this device),
   reading the settings, uploading, publishing and going back. Every write is allowed or refused by Supabase's own rules
   for the owner's account; nothing here can pass them. */
(function () {
  'use strict';
  const SB = 'https://oirphxkoynjmqwaloexa.supabase.co', KEY = 'sb_publishable_R-BG_tD3-9CVAU3rL2yFwQ_nak88-jo', STORE = 'waqar-inbox-session';
  const FILES = SB + '/storage/v1/object/public/panel-files/';
  const copy = (x) => (x === undefined ? undefined : JSON.parse(JSON.stringify(x)));
  /* A message for the owner, as it is shown. */
  class Say extends Error { constructor(text, code) { super(text); this.code = code; } }
  const SIGNIN = () => new Say('سجّل دخولك من «الملاحظات» أول، وارجع هنا', 'signin');

  function session() { try { return JSON.parse(localStorage.getItem(STORE) || 'null'); } catch { return null; } }
  let renewing = null;
  async function token() {
    const s = session();
    if (!s || !s.refresh_token) throw SIGNIN();
    if (s.access_token && s.expires_at - 60000 > Date.now()) return s.access_token;
    // One renewal at a time: a refresh token works once.
    renewing = renewing || (async () => {
      const r = await fetch(SB + '/auth/v1/token?grant_type=refresh_token', { method: 'POST', headers: { apikey: KEY, 'Content-Type': 'application/json' }, body: JSON.stringify({ refresh_token: s.refresh_token }) });
      if (!r.ok) throw r.status >= 500 ? new Say('ما قدرت أتأكد من دخولك الحين. جرّب بعد شوي') : SIGNIN();
      const t = await r.json();
      localStorage.setItem(STORE, JSON.stringify({ access_token: t.access_token, refresh_token: t.refresh_token, email: (t.user && t.user.email) || s.email || '', expires_at: Date.now() + (t.expires_in || 3600) * 1000 }));
      return t.access_token;
    })().finally(() => { renewing = null; });
    return renewing;
  }

  async function net(url, options) {
    try { return await fetch(url, options); } catch (e) { if (e && e.name === 'AbortError') throw e; throw new Say('ما فيه اتصال بالنت. جرّب مرة ثانية', 'net'); }
  }
  async function rows() {
    const r = await net(SB + '/rest/v1/app_config?select=key,value', { headers: { apikey: KEY }, cache: 'no-store' });
    if (!r.ok) throw new Say('ما قدرت أقرا إعدادات التطبيق. جرّب بعد شوي');
    return Object.fromEntries((await r.json()).map((x) => [x.key, x.value]));
  }
  /** The names as people have them: the owner's list when there is one, else the app's own. */
  async function names(all) {
    const file = all.names_of_allah && all.names_of_allah.file;
    const r = await net(file ? FILES + file : '/names/names.json', { cache: file ? 'default' : 'no-store' });
    if (!r.ok) throw new Say('ما قدرت أقرا قائمة الأسماء. جرّب بعد شوي');
    return r.json();
  }
  let appData = null;
  const data = () => (appData = appData || net('/assistant/app.json').then((r) => { if (!r.ok) throw new Say('ما اكتمل فتح الصفحة. حدّثها'); return r.json(); }).catch((e) => { appData = null; throw e; }));
  let mushaf = null;
  const verses = () => (mushaf = mushaf || net('/names/verses.json').then((r) => r.json()).catch((e) => { mushaf = null; throw e; }));

  async function sha(blob) {
    const h = new Uint8Array(await crypto.subtle.digest('SHA-256', await blob.arrayBuffer()));
    return [...h].map((x) => x.toString(16).padStart(2, '0')).join('').slice(0, 20);
  }
  /** Puts a file in the public bucket under its own fingerprint, so a file already published never changes. */
  async function upload(folder, blob, ext) {
    if (blob.size > 5 * 1024 * 1024) throw new Say('الملف أكبر من 5 ميقا');
    const path = `${folder}/${await sha(blob)}.${ext}`;
    const r = await net(SB + '/storage/v1/object/panel-files/' + path, { method: 'POST', headers: { apikey: KEY, Authorization: 'Bearer ' + (await token()), 'Content-Type': blob.type, 'x-upsert': 'true', 'cache-control': '31536000' }, body: blob });
    if (r.status === 401 || r.status === 403) throw new Say('الحساب هذا ما يقدر ينشر. ادخل بحسابك من «الملاحظات»', 'owner');
    if (!r.ok) throw new Say('ما ارتفع الملف، جرّب مرة ثانية');
    return path;
  }

  /** Publishes `drafts` ({key: value}), each made from `base` ({key: value then}). When one was changed elsewhere since,
      nothing is published. Gives back the settings as they are now. */
  async function publish(drafts, base) {
    const tk = await token(), now = await rows();
    const stale = Object.keys(drafts).filter((k) => k !== 'names_list' && JSON.stringify(sorted(now[k])) !== JSON.stringify(sorted(base[k])));
    if ('names_list' in drafts && (now.names_of_allah || {}).file !== (base.names_of_allah || {}).file) stale.push('names_list');
    if (stale.length) throw Object.assign(new Say('فيه شي تغيّر من مكان ثاني بعد ما جهّزت هذا، فما نشرته عشان ما يضيع', 'stale'), { keys: stale });
    const out = { ...drafts };
    if (out.names_list) {
      const file = await upload('names', new Blob([JSON.stringify(out.names_list)], { type: 'application/json' }), 'json');
      out.names_of_allah = { ...(out.names_of_allah || now.names_of_allah || {}), file };
      delete out.names_list;
    }
    // null takes a setting away, so the apps go back to their own.
    const gone = Object.keys(out).filter((key) => out[key] === null), list = Object.keys(out).filter((key) => out[key] !== null).map((key) => ({ key, value: out[key] }));
    if (JSON.stringify({ ...now, ...out }).length > 900 * 1024) throw new Say('الإعدادات صارت أكبر من اللي يقدر التطبيق يقراه. احذف شي منها أول');
    const auth = { apikey: KEY, Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json' };
    const calls = [];
    if (list.length) calls.push(() => net(SB + '/rest/v1/app_config?on_conflict=key', { method: 'POST', headers: { ...auth, Prefer: 'resolution=merge-duplicates,return=representation' }, body: JSON.stringify(list) }));
    if (gone.length) calls.push(() => net(SB + `/rest/v1/app_config?key=in.(${gone.join(',')})`, { method: 'DELETE', headers: { ...auth, Prefer: 'return=representation' } }));
    for (const [i, call] of calls.entries()) {
      const r = await call();
      if (r.status === 401 || r.status === 403) throw new Say('الحساب هذا ما يقدر ينشر. ادخل بحسابك من «الملاحظات»', 'owner');
      if (!r.ok) throw new Say('ما وصل النشر. جرّب مرة ثانية');
      const saved = await r.json(), wanted = list.length && i === 0 ? list.length : gone.filter((k) => k in now).length;
      if (!Array.isArray(saved) || saved.length < wanted) throw new Say('الحساب هذا ما يقدر ينشر. ادخل بحسابك من «الملاحظات»', 'owner');
    }
    // The editor in the first tab takes the new settings too; its own unpublished changes stay.
    try { parent.waqarLink && parent.waqarLink.reload(); } catch { /* opened alone */ }
    const after = { ...now, ...out }; gone.forEach((k) => delete after[k]);
    return after;
  }
  const sorted = (v) => (Array.isArray(v) ? v.map(sorted) : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map((k) => [k, sorted(v[k])])) : v === undefined ? null : v);

  /** Settings with changes in the first tab that are not published yet. */
  function elsewhere() { try { return (parent.waqarLink && parent.waqarLink.drafts && parent.waqarLink.drafts()) || []; } catch { return []; } }
  const go = (tab) => { if (parent !== window) parent.postMessage({ waqarGo: tab }, location.origin); else location.href = '/#notes'; };

  window.WaqarPanel = { SB, KEY, FILES, Say, copy, sorted, token, rows, names, data, verses, upload, publish, elsewhere, go, signedIn: () => !!(session() || {}).refresh_token, net };
})();
