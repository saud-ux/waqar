// D278: node --test docs/backend/panel-tools/*.test.mjs   (no network: the push service's side is played here with Node's own crypto)
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createECDH, createDecipheriv, hkdfSync, randomBytes, webcrypto } from 'node:crypto';
import { makeKeys, seal, signature, words, bytes } from '../functions/feedback-notify/webpush.ts';

const b64 = (b) => Buffer.from(b).toString('base64url');
test('only the device can open the message', async () => {
  const me = createECDH('prime256v1'); me.generateKeys(); const auth = randomBytes(16);
  const box = Buffer.from(await seal('ملاحظة جديدة ✓', { endpoint: 'https://x/y', p256dh: b64(me.getPublicKey()), auth: b64(auth) }));
  const salt = box.subarray(0, 16), size = box.readUInt32BE(16), from = box.subarray(21, 21 + box[20]), body = box.subarray(21 + box[20]);
  assert.equal(size, 4096); assert.equal(from.length, 65);
  const secret = hkdfSync('sha256', me.computeSecret(from), auth, Buffer.concat([Buffer.from('WebPush: info\0'), me.getPublicKey(), from]), 32);
  const part = (info, n) => Buffer.from(hkdfSync('sha256', Buffer.from(secret), salt, Buffer.from(info), n));
  const open = createDecipheriv('aes-128-gcm', part('Content-Encoding: aes128gcm\0', 16), part('Content-Encoding: nonce\0', 12));
  open.setAuthTag(body.subarray(-16));
  const clear = Buffer.concat([open.update(body.subarray(0, -16)), open.final()]);
  assert.equal(clear.at(-1), 2); assert.equal(clear.subarray(0, -1).toString(), 'ملاحظة جديدة ✓');
});
test('the push service can check who sends', async () => {
  const keys = await makeKeys(), line = await signature('https://web.push.apple.com/abc', keys, 'https://panel.example');
  const [, head, claims, sig, key] = line.match(/^vapid t=([^.]+)\.([^.]+)\.([^,]+), k=(.+)$/);
  const pub = await webcrypto.subtle.importKey('raw', bytes(key), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify']);
  assert.ok(await webcrypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, pub, bytes(sig), Buffer.from(head + '.' + claims)));
  const c = JSON.parse(Buffer.from(claims, 'base64url'));
  assert.equal(c.aud, 'https://web.push.apple.com'); assert.ok(c.exp - Date.now() / 1000 < 86400);
});
test('what the notification says', () => {
  assert.equal(words({ kind: 'problem', message: ' أ \n ب ', device: 'iPhone' }).body, 'أ ب');
  assert.equal(words({ kind: 'suggestion', message: 'x'.repeat(500), device: null }).body.length, 160);
  assert.equal(words({ kind: 'suggestion', message: 'x', device: 'tajweed-review' }).url, '/tajweed-notes/');
});
test('the panel shows the message and opens its page', async () => {
  const on = {}, shown = [], opened = [], told = [], wait = [];
  const open = [{ url: 'https://p.example/#edit', focus: async () => {}, postMessage: (m) => told.push(m) }];
  const self = { addEventListener: (n, f) => { on[n] = f; }, location: { origin: 'https://p.example' }, registration: { showNotification: async (t, o) => shown.push([t, o]) },
    clients: { matchAll: async () => open, openWindow: async (u) => opened.push(u), claim() {} }, skipWaiting() {} };
  new Function('self', readFileSync(new URL('../panel-site/sw.js', import.meta.url), 'utf8'))(self);
  const waitUntil = (p) => wait.push(p);
  on.push({ data: { json: () => ({ title: 'عنوان', body: 'نص', url: '/#notes', tag: 'note-1' }) }, waitUntil });
  on.push({ data: null, waitUntil });
  assert.equal(shown[0][0], 'عنوان'); assert.equal(shown[0][1].tag, 'note-1'); assert.ok(shown[1][1].body);
  const tap = async (url) => { on.notificationclick({ notification: { close() {}, data: { url } }, waitUntil }); await Promise.all(wait); };
  await tap('/#notes'); assert.deepEqual(told, [{ waqar: 'open', url: '/#notes' }]);
  await tap('/tajweed-notes/'); await tap('https://other.example/'); assert.deepEqual(opened, ['https://p.example/tajweed-notes/']);
});
