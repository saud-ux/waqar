/* D267: the assistant's side in the page: the conversation, its tools, and the drafts they make. The model itself is asked
   through the edge function `panel-assistant` (docs/backend/functions/panel-assistant), which holds its instructions and the
   list of these tools; keep the names here and there the same. Nothing here publishes. */
(function (root) {
  'use strict';
  const R = root.WaqarRules, copy = (x) => (x === undefined ? undefined : JSON.parse(JSON.stringify(x)));
  const MAX_TURNS = 14, MAX_MESSAGES = 50;
  /* For comparing what was typed with what is in the app: no vowel marks, one form of alef, ya and ta marbuta. */
  const bare = (t) => String(t).replace(/[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]/g, '').replace(/[ٱأإآ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/\s+/g, ' ').trim().toLowerCase();
  const flat = (t) => String(t).replace(/\s+/g, ' ').trim();
  /* Religious words are taken from the owner, never made: these fields of these settings. */
  const FAITH = {
    adhkar: (v) => [...Object.entries((v && v.entries) || {}).flatMap(([id, e]) => [[id, e.text], [id, e.source]]), ...((v && v.added) || []).flatMap((a) => [[a.id, a.text], [a.id, a.source]])],
    names_list: (v) => [[null, v && v.tafsirName], ...((v && v.names) || []).flatMap((n) => [[n.id, n.name], [n.id, n.meaning], [n.id, n.meaningSource], [n.id, n.hadith], [n.id, n.hadithSource], ...(n.verses || []).map((x) => [n.id, x.tafsir])])],
  };

  class Brain {
    /** `call(messages, on, signal)` asks the model once and gives {stop, content}; `verses()` gives the mushaf's words. */
    constructor({ data, rows, names, verses, call }) {
      Object.assign(this, { data, rows, names, verses, call });
      this.messages = []; this.said = []; this.notes = []; this.drafts = {}; this.says = {};
    }
    published(key) { return key === 'names_list' ? this.names : this.rows[key]; }
    now(key) { return key in this.drafts ? this.drafts[key] : this.published(key); }
    context() { return { ...this.data, rows: { ...this.rows, ...this.drafts } }; }

    /** Another model does not read this one's thinking, so the conversation goes on from its words alone. The drafts stay. */
    fresh() {
      if (!this.messages.length) return;
      this.messages = [];
      this.notes.unshift('Earlier in this conversation: ' + this.said.slice(-8).map((s) => `${s.who === 'me' ? 'owner' : 'you'}: ${s.text}`).join('\n'));
    }

    /** Takes a draft away. `note` tells the model about it with the owner's next words. */
    drop(key, note = true) { delete this.drafts[key]; delete this.says[key]; if (note) this.notes.push(`The owner removed the draft of ${key}.`); }
    /** After publishing: the settings now, with nothing waiting. */
    settle(rows, names, what) { this.rows = rows; this.names = names; const keys = what || Object.keys(this.drafts); keys.forEach((k) => this.drop(k, false)); this.notes.push(`The owner published: ${keys.join(', ')}.`); }

    /** The owner's words in, the answer's words out. A turn that fails leaves the conversation as it was. */
    async ask(text, on = {}, signal) {
      if (this.messages.length > MAX_MESSAGES) this.fresh();
      const notes = this.notes;
      const from = this.messages.length, before = { drafts: copy(this.drafts), says: copy(this.says) };
      const waiting = Object.keys(this.drafts);
      const aside = [...notes, waiting.length ? `Drafts waiting for the owner now: ${waiting.join(', ')}.` : ''].filter(Boolean).join('\n');
      this.messages.push({ role: 'user', content: aside ? [{ type: 'text', text: `<panel>\n${aside}\n</panel>` }, { type: 'text', text }] : text });
      this.said.push({ who: 'me', text });
      const words = [];
      try {
        for (let turn = 0; ; turn++) {
          if (turn >= MAX_TURNS) throw Object.assign(new Error('turns'), { code: 'turns' });
          const { stop, content } = await this.call(this.messages, on, signal);
          if (stop === 'refusal') throw Object.assign(new Error('refusal'), { code: 'refusal' });
          if (stop !== 'end_turn' && stop !== 'tool_use') throw Object.assign(new Error(stop), { code: stop === 'max_tokens' ? 'long' : 'busy' });
          words.push(...content.filter((b) => b.type === 'text' && b.text.trim()).map((b) => b.text.trim()));
          this.messages.push({ role: 'assistant', content });
          const uses = content.filter((b) => b.type === 'tool_use');
          if (stop === 'end_turn' || !uses.length) break;
          const results = [];
          for (const use of uses) {
            if (on.step) on.step(use.name, use.input);
            let out, bad = false;
            try { out = await this.run(use.name, use.input); } catch (e) { out = e.message; bad = true; }
            results.push({ type: 'tool_result', tool_use_id: use.id, content: typeof out === 'string' ? out : JSON.stringify(out), ...(bad ? { is_error: true } : {}) });
          }
          this.messages.push({ role: 'user', content: results });
          if (on.next) on.next();
        }
      } catch (e) {
        this.messages.length = from; this.said.pop(); this.drafts = before.drafts; this.says = before.says;
        throw e;
      }
      this.notes = [];
      const answer = words.join('\n\n');
      this.said.push({ who: 'it', text: answer });
      return answer;
    }

    async run(name, input) {
      const i = input && typeof input === 'object' ? input : {};
      if (name === 'read_settings') {
        if (!Array.isArray(i.keys) || !i.keys.length) throw new Error('keys must be a list of settings');
        return Object.fromEntries(i.keys.map((k) => [k, !(k in R.KEYS) ? 'there is no such setting' : (this.now(k) ?? null)]));
      }
      if (name === 'find') return this.find(i.in, i.text);
      if (name === 'change_setting') return this.change(i);
      if (name === 'drop_change') { if (!(i.key in this.drafts)) throw new Error('there is no draft of it'); this.drop(i.key, false); return 'done'; }
      throw new Error(`there is no tool ${name}`);
    }

    async find(where, text) {
      if (typeof text !== 'string') throw new Error('text must be text');
      const q = bare(text), parts = q.split(' ').filter(Boolean), MAX = 25;
      const rank = (t) => { const b = bare(t); return !q ? 1 : b === q ? 4 : b.startsWith(q) ? 3 : b.includes(q) ? 2 : parts.every((p) => b.includes(p)) ? 1 : 0; };
      const best = (list, of) => list.map((x) => [Math.max(...of(x).map(rank)), x]).filter((x) => x[0]).sort((a, b) => b[0] - a[0]).map((x) => x[1]);
      const some = (list) => ({ found: list.length, results: list.slice(0, MAX) });
      if (where === 'words') {
        const s = this.now('strings') || {}, ar = s.ar || {}, en = s.en || {};
        return some(best(Object.keys(this.data.words), (k) => [k, this.data.words[k], ar[k] || '', en[k] || '']).map((k) => ({ text: k, en: this.data.words[k], ...(ar[k] ? { now: ar[k] } : {}), ...(en[k] ? { en_now: en[k] } : {}) })));
      }
      if (where === 'adhkar') {
        const a = this.now('adhkar') || {}, list = [...this.data.adhkar, ...(a.added || []).map((x) => ({ id: x.id, sec: x.section, t: x.text, c: x.count, src: x.source }))];
        const names = Object.fromEntries(this.data.sections);
        return some(best(list, (x) => [x.t, x.id, names[x.sec] || '', ((a.entries || {})[x.id] || {}).text || '']).map((x) => ({ id: x.id, section: x.sec, text: x.t, count: x.c, source: x.src, has_quran: !!x.q, ...((a.entries || {})[x.id] ? { changed: a.entries[x.id] } : {}) })));
      }
      if (where === 'verses') {
        const v = await this.verses(), m = /^(\d{1,3}):(\d{1,3})$/.exec(text.trim()), one = (s, a) => ({ verse: `${s + 1}:${a + 1}`, surah: this.data.surahs[s], text: v[s][a] });
        if (m) return v[m[1] - 1] && v[m[1] - 1][m[2] - 1] ? some([one(m[1] - 1, m[2] - 1)]) : some([]);
        if (!q) throw new Error('say some words of the verse, or a surah');
        const surah = bare(text.replace(/^\s*سورة\s+/, '')), at = this.data.surahs.findIndex((n) => bare(n).replace(/^ال/, '') === surah.replace(/^ال/, ''));
        if (at >= 0) return { surah: this.data.surahs[at], number: at + 1, verses: v[at].length, results: v[at].slice(0, 10).map((_, a) => one(at, a)) };
        // The Uthmani script leaves many alefs out, so both sides are compared without them.
        const thin = (t) => bare(t).replace(/ا/g, ''), want = thin(text), out = [];
        v.forEach((s, i) => s.forEach((t, a) => { if (thin(t).includes(want)) out.push(one(i, a)); }));
        return some(out);
      }
      if (where === 'names') {
        const all = this.now('names_list').names;
        return q ? some(best(all, (n) => [n.name, n.meaning || '']).slice(0, 6)) : { found: all.length, results: all.map((n) => ({ id: n.id, name: n.name })) };
      }
      if (['reciters', 'widgets', 'templates', 'fonts'].includes(where)) {
        const extra = where === 'reciters' ? (this.now('reciters') || []).filter((r) => /^r-/.test(r.id)) : [];
        return { results: best([...this.data[where], ...extra], (x) => [x.name || '', x.id]) };
      }
      throw new Error('in must be one of: words, adhkar, verses, names, reciters, widgets, templates, fonts');
    }

    change({ key, ops, say }) {
      if (!(key in R.KEYS)) throw new Error(`there is no setting ${key}`);
      if (!Array.isArray(ops) || !ops.length || !ops.every((o) => o && typeof o === 'object')) throw new Error('ops must be a list of changes');
      if (typeof say !== 'string' || !say.trim()) throw new Error('say is required');
      const was = this.now(key), next = R.apply(was, ops);
      if (key === 'names_of_allah' && next && next.file !== (this.rows.names_of_allah || {}).file) throw new Error('file is set by the panel itself; the names are changed in names_list');
      const wrong = R.check(key, next, this.context());
      if (wrong.length) throw new Error('Not changed:\n' + wrong.join('\n'));
      const made = this.unquoted(key, was, next);
      if (made) throw new Error(`Not changed: these religious words did not come from the owner as they are: "${made.slice(0, 120)}". Use exactly what the owner wrote, or ask them for it.`);
      if (JSON.stringify(sorted(next)) === JSON.stringify(sorted(this.published(key) ?? null))) { this.drop(key, false); return 'This is what is published already, so there is nothing to change.'; }
      this.drafts[key] = next; (this.says[key] = this.says[key] || []).push(say.trim());
      return R.diff(was ?? undefined, next).slice(0, 20).length ? 'done, waiting for the owner' : 'nothing changed';
    }

    /** The first religious text in `next` that is neither in the setting already, the app's own, nor in the owner's words. */
    unquoted(key, was, next) {
      if (!FAITH[key]) return null;
      const known = new Set([...FAITH[key](was), ...FAITH[key](this.published(key))].map(([id, t]) => id + '|' + t)), typed = flat(this.said.filter((s) => s.who === 'me').map((s) => s.text).join('\n'));
      const app = new Map(this.data.adhkar.flatMap((x) => [[x.id + '|' + x.t, 1], [x.id + '|' + x.src, 1]]));
      const hit = FAITH[key](next).find(([id, t]) => typeof t === 'string' && t.trim() && !known.has(id + '|' + t) && !app.has(id + '|' + t) && !typed.includes(flat(t)));
      return hit ? hit[1] : null;
    }

    save() { return { drafts: this.drafts, says: this.says, said: this.said.slice(-40), base: Object.fromEntries(Object.keys(this.drafts).filter((k) => k !== 'names_list').map((k) => [k, this.rows[k] ?? null])), file: (this.rows.names_of_allah || {}).file || null }; }
    /** What was waiting when the page was closed; a draft whose setting has changed since is left out. */
    restore(kept) {
      if (!kept || typeof kept !== 'object') return [];
      const lost = [];
      for (const key of Object.keys(kept.drafts || {})) {
        const same = key === 'names_list' ? ((this.rows.names_of_allah || {}).file || null) === kept.file : JSON.stringify(sorted((kept.base || {})[key] ?? null)) === JSON.stringify(sorted(this.rows[key] ?? null));
        if (same && key in R.KEYS) { this.drafts[key] = kept.drafts[key]; this.says[key] = (kept.says || {})[key] || []; } else lost.push(key);
      }
      this.said = (kept.said || []).slice(-40);
      if (this.said.length) this.notes.push('Earlier in this conversation: ' + this.said.slice(-8).map((s) => `${s.who === 'me' ? 'owner' : 'you'}: ${s.text}`).join('\n'));
      return lost;
    }
  }
  const sorted = (v) => (Array.isArray(v) ? v.map(sorted) : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map((k) => [k, sorted(v[k])])) : v);

  /** The call to the edge function, read line by line. `choice()` is the model and the effort the owner picked. */
  function connect({ url, key, token, choice = () => ({}), fetcher = fetch }) {
    return async (messages, on, signal) => {
      let r;
      const headers = { apikey: key, Authorization: 'Bearer ' + (await token()), 'Content-Type': 'application/json' };
      try { r = await fetcher(url, { method: 'POST', headers, body: JSON.stringify({ messages, ...choice() }), signal }); } catch (e) { throw e && e.name === 'AbortError' ? e : Object.assign(new Error('net'), { code: 'net' }); }
      if (!r.ok) { const j = await r.json().catch(() => ({})); throw Object.assign(new Error(j.error || r.status), { code: r.status === 404 ? 'not_configured' : r.status === 401 ? 'not_allowed' : j.error || 'busy' }); }
      const reader = r.body.getReader(), decode = new TextDecoder(); let rest = '', done = null;
      const line = (l) => {
        if (!l.trim()) return;
        const m = JSON.parse(l);
        if (m.t === 'text' && on.text) on.text(m.text); else if (m.t === 'again' && on.again) on.again();
        else if (m.t === 'error') throw Object.assign(new Error(m.error), { code: m.error }); else if (m.t === 'message') done = m;
      };
      try {
        for (;;) { const { value, done: end } = await reader.read(); if (value) { rest += decode.decode(value, { stream: true }); const all = rest.split('\n'); rest = all.pop(); all.forEach(line); } if (end) break; }
        line(rest);
      } catch (e) { reader.cancel().catch(() => {}); throw e.code || e.name === 'AbortError' ? e : Object.assign(new Error('cut'), { code: 'net' }); }
      if (!done) throw Object.assign(new Error('cut'), { code: 'net' });
      return done;
    };
  }

  root.WaqarBrain = { Brain, connect, bare };
})(typeof globalThis !== 'undefined' ? globalThis : this);
