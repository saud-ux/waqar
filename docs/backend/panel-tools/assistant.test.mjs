// D267: node --test docs/backend/panel-tools/*.test.mjs   (no network, no model: its answers are written here)
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const site = new URL('../panel-site/', import.meta.url), read = (p) => readFileSync(new URL(p, site), 'utf8');
globalThis.window = globalThis;
for (const f of ['rules', 'brain', 'words']) (0, eval)(read(`assistant/${f}.js`));
const { WaqarRules: R, WaqarBrain: B, WaqarWords: W } = globalThis;
const data = JSON.parse(read('assistant/app.json')), names = JSON.parse(read('names/names.json')), verses = JSON.parse(read('names/verses.json'));
const use = (id, name, input) => ({ type: 'tool_use', id, name, input });
/** A model that answers with `script`, one list of blocks after another, and keeps what it was sent. */
function brain(script = [], rows = {}) {
  const sent = [];
  const b = new B.Brain({ data, rows, names, verses: async () => verses, call: async (messages) => {
    sent.push(structuredClone(messages)); const content = script.shift();
    return Array.isArray(content) ? { stop: content.some((x) => x.type === 'tool_use') ? 'tool_use' : 'end_turn', content } : content;
  } });
  return Object.assign(b, { sent });
}
const text = (t) => ({ type: 'text', text: t });

test('a change becomes a draft, and the setting itself is not touched', async () => {
  const rows = { look: { corners: 1.2 } };
  const b = brain([[use('1', 'read_settings', { keys: ['look'] })], [use('2', 'change_setting', { key: 'look', say: 'كبّرت كلام الرئيسية', ops: [{ op: 'set', path: ['text', 'home'], value: 1.1 }] })], [text('جاهز، راجعه وانشره.')]], rows);
  assert.equal(await b.ask('كبّر خط الرئيسية'), 'جاهز، راجعه وانشره.');
  assert.deepEqual(b.drafts.look, { corners: 1.2, text: { home: 1.1 } });
  assert.deepEqual(rows, { look: { corners: 1.2 } });
  assert.deepEqual(W.lines('look', rows.look, b.drafts.look, data), [{ what: 'حجم الكلام، الرئيسية', from: { text: 'الأساسي', quiet: true }, to: { text: '110%' }, gone: false }]);
  assert.equal(b.sent[2].at(-1).content[0].tool_use_id, '2');
});

test('what the apps would refuse goes back to the model, and nothing is drafted', async () => {
  const bad = (key, value) => [use('1', 'change_setting', { key, say: 'x', ops: [{ op: 'set', path: [], value }] })];
  for (const [key, value] of [['look', { text: { home: 3 } }], ['look', { colors: { light: { ink: '#CCCCCC' } } }], ['strings', { ar: { 'كلام ما هو موجود': 'x' } }], ['strings', { ar: { 'الصفحة {} من 604': 'الصفحة' } }],
    ['daily', { verses: ['115:1'] }], ['prayer_offsets', { fajr: 5 }], ['more_rows', [{ id: 'location', hidden: true }]], ['share_texts', { dhikr: ['NOPE'] }], ['umrah_points', {}],
    ['adhkar', { entries: { MORNING_H75: { text: 'غير القرآن' } } }], ['names_of_allah', { file: 'names/x.json' }]]) {
    const b = brain([bad(key, value), [text('ما يصير')]]);
    await b.ask('جرّب');
    assert.deepEqual(b.drafts, {}, key); assert.equal(b.sent[1].at(-1).content[0].is_error, true, key);
  }
});

test('religious words are only the owner\'s own', async () => {
  const hadith = 'نص تجريبي لا أصل له، للفحص فقط', put = (t) => [use('1', 'change_setting', { key: 'names_list', say: 'x', ops: [{ op: 'set', path: ['names', 'id:2', 'hadith'], value: t }, { op: 'set', path: ['names', 'id:2', 'hadithSource'], value: 'مصدر للفحص' }] })];
  let b = brain([put(hadith), [text('لازم يجيني منك')]]);
  await b.ask('اكتب حديث لهذا الاسم من مصدر للفحص');
  assert.deepEqual(b.drafts, {});
  assert.match(b.sent[1].at(-1).content[0].content, /did not come from the owner/);
  b = brain([put(hadith), [text('جاهز')]]);
  await b.ask(`حط هذا: ${hadith}\nمصدر للفحص`);
  assert.equal(b.drafts.names_list.names.find((n) => n.id === 2).hadith, hadith);
  const dhikr = data.adhkar.find((x) => !x.q);
  b = brain([[use('1', 'change_setting', { key: 'adhkar', say: 'x', ops: [{ op: 'set', path: ['entries', dhikr.id, 'text'], value: dhikr.t + ' زيادة' }] })], [text('لا')]]);
  await b.ask('كمّل الذكر');
  assert.deepEqual(b.drafts, {});
  b = brain([[use('1', 'change_setting', { key: 'adhkar', say: 'خليته 7', ops: [{ op: 'set', path: ['entries', dhikr.id, 'count'], value: 7 }] })], [text('جاهز')]]);
  await b.ask('خله سبع مرات');
  assert.equal(b.drafts.adhkar.entries[dhikr.id].count, 7);
});

test('a failed answer leaves the conversation and the drafts as they were', async () => {
  const b = brain([[use('1', 'change_setting', { key: 'numbers', say: 'x', ops: [{ op: 'set', path: ['iftar_minutes'], value: 15 }] })], { stop: 'refusal', content: [] }, [text('أهلًا')]]);
  await assert.rejects(b.ask('غيّر'), { code: 'refusal' });
  assert.deepEqual([b.drafts, b.messages, b.said], [{}, [], []]);
  assert.equal(await b.ask('هلا'), 'أهلًا');
  assert.equal(b.messages.length, 2);
});

test('the conversation only grows, and the model hears what the owner did with the drafts', async () => {
  const set = (id, n) => [use(id, 'change_setting', { key: 'numbers', say: 'x', ops: [{ op: 'set', path: ['iftar_minutes'], value: n }] })];
  const b = brain([set('1', 15), [text('جاهز')], set('2', 25), [text('جاهز')], [text('تمام')]]);
  await b.ask('خمستعش'); const first = JSON.stringify(b.messages);
  b.drop('numbers'); await b.ask('لا، خمس وعشرين');
  assert.ok(JSON.stringify(b.messages).startsWith(first.slice(0, -1)));
  assert.match(b.sent[2].at(-1).content[0].text, /removed the draft of numbers/);
  b.settle({ numbers: { iftar_minutes: 25 } }, names); await b.ask('شكرًا');
  assert.match(b.sent.at(-1).at(-1).content[0].text, /published: numbers/);
  assert.deepEqual(b.drafts, {});
});

test('finding by typed words: no vowel marks, any alef', async () => {
  const b = brain();
  assert.equal((await b.find('verses', 'الله لا اله الا هو الحي القيوم')).results[0].verse, '2:255');
  assert.equal((await b.find('verses', '2:255')).found, 1);
  assert.equal((await b.find('verses', 'الكهف')).number, 18);
  assert.equal((await b.find('names', 'اللطيف')).results[0].name, 'اللطيف');
  assert.equal((await b.find('names', '')).results.length, 99);
  assert.ok((await b.find('words', 'مواقيت الصلاه')).results.some((x) => x.text === 'مواقيت الصلاة'));
  assert.ok((await b.find('adhkar', 'سبحان الله وبحمده')).results.some((x) => x.id === 'MORNING_H91'));
});

test('drafts come back after closing, except one whose setting changed since', () => {
  const a = brain([], { numbers: { iftar_minutes: 20 }, look: {} });
  a.change({ key: 'numbers', say: 'x', ops: [{ op: 'set', path: ['iftar_minutes'], value: 15 }] }); a.change({ key: 'look', say: 'x', ops: [{ op: 'set', path: ['corners'], value: 0 }] });
  const kept = JSON.parse(JSON.stringify(a.save()));
  const b = brain([], { look: {}, numbers: { iftar_minutes: 30 } });
  assert.deepEqual(b.restore(kept), ['numbers']);
  assert.deepEqual(b.drafts, { look: { corners: 0 } });
});

test('paths: by id, by place, moving, and what is not there', () => {
  const list = [{ id: 'a' }, { id: 'b' }, { id: 'c' }];
  assert.deepEqual(R.apply(list, [{ op: 'move', path: ['id:c'], to: 0 }, { op: 'set', path: ['id:a', 'hidden'], value: true }, { op: 'insert', path: ['-'], value: { id: 'd' } }, { op: 'remove', path: [2] }]).map((x) => x.id + (x.hidden ? '!' : '')), ['c', 'a!', 'd']);
  assert.deepEqual(R.apply(null, [{ op: 'set', path: ['ar', 'يومك'], value: 'يومي' }]), { ar: { 'يومك': 'يومي' } });
  assert.throws(() => R.apply(list, [{ op: 'set', path: ['id:z', 'hidden'], value: true }]));
  assert.throws(() => R.apply({}, [{ op: 'set', path: ['__proto__', 'x'], value: 1 }]));
  assert.deepEqual(R.diff(list, [list[1], list[0], list[2]]), [{ at: '/', order: true, from: ['a', 'b', 'c'], to: ['b', 'a', 'c'] }]);
});

test('the answer of the edge function, cut anywhere', async () => {
  const lines = ['{"t":"beat"}', '{"t":"text","text":"أه"}', '{"t":"text","text":"لًا"}', '{"t":"message","stop":"end_turn","content":[{"type":"text","text":"أهلًا"}]}', ''].join('\n'), bytes = new TextEncoder().encode(lines);
  const body = (n) => new ReadableStream({ start(c) { for (let i = 0; i < bytes.length; i += n) c.enqueue(bytes.slice(i, i + n)); c.close(); } });
  const call = (r) => B.connect({ url: 'x', key: 'k', token: async () => 't', fetcher: async () => r });
  for (const n of [1, 7, 1000]) { let got = ''; const m = await call(new Response(body(n)))([], { text: (t) => (got += t) }); assert.equal(got, 'أهلًا'); assert.equal(m.stop, 'end_turn'); }
  await assert.rejects(call(new Response('{"t":"error","error":"no_credit"}\n'))([], {}), { code: 'no_credit' });
  await assert.rejects(call(new Response('{"t":"beat"}\n'))([], {}), { code: 'net' });
  await assert.rejects(call(new Response('{"error":"day_limit"}', { status: 429 }))([], {}), { code: 'day_limit' });
});

test('another model starts from the words alone, and the drafts stay', async () => {
  const b = brain([[use('1', 'change_setting', { key: 'numbers', say: 'x', ops: [{ op: 'set', path: ['iftar_minutes'], value: 15 }] })], [text('جاهز')], [text('تمام')]]);
  b.fresh(); assert.deepEqual(b.notes, []);
  await b.ask('خمستعش'); b.fresh(); await b.ask('وبعد؟');
  assert.equal(b.sent[2].length, 1);
  assert.match(b.sent[2][0].content[0].text, /owner: خمستعش\nyou: جاهز/);
  assert.match(b.sent[2][0].content[0].text, /Drafts waiting for the owner now: numbers/);
  assert.equal(b.drafts.numbers.iftar_minutes, 15);
});

test('the picked model and effort go with every request', async () => {
  let body; const answer = '{"t":"message","stop":"end_turn","content":[]}\n';
  const call = B.connect({ url: 'x', key: 'k', token: async () => 't', choice: () => ({ model: 'm-1', effort: 'high' }), fetcher: async (_, o) => { body = JSON.parse(o.body); return new Response(answer); } });
  await call([{ role: 'user', content: 'x' }], {});
  assert.deepEqual([body.model, body.effort, body.messages.length], ['m-1', 'high', 1]);
});
