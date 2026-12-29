// Web Push with nothing but WebCrypto: the message is sealed for one device (RFC 8291, aes128gcm) and the request is
// signed with the panel's own key (VAPID, RFC 8292). The push service in between cannot read it.
export type Device = { endpoint: string; p256dh: string; auth: string };
export type Keys = { public_key: string; private_key: JsonWebKey };

const text = (s: string) => new TextEncoder().encode(s);
export function b64url(data: Uint8Array): string {
  let s = "";
  for (const b of data) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
export function bytes(s: string): Uint8Array {
  return Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
}
function join(...parts: Uint8Array[]): Uint8Array {
  const all = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let at = 0;
  for (const p of parts) { all.set(p, at); at += p.length; }
  return all;
}
async function hkdf(salt: Uint8Array, secret: Uint8Array, info: Uint8Array, length: number): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey("raw", secret, "HKDF", false, ["deriveBits"]);
  return new Uint8Array(await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt, info }, key, length * 8));
}

export async function makeKeys(): Promise<Keys> {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]) as CryptoKeyPair;
  return {
    public_key: b64url(new Uint8Array(await crypto.subtle.exportKey("raw", pair.publicKey))),
    private_key: await crypto.subtle.exportKey("jwk", pair.privateKey),
  };
}

export async function seal(message: string, device: Device): Promise<Uint8Array> {
  const theirs = bytes(device.p256dh), salt = crypto.getRandomValues(new Uint8Array(16));
  const pair = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]) as CryptoKeyPair;
  const mine = new Uint8Array(await crypto.subtle.exportKey("raw", pair.publicKey));
  const other = await crypto.subtle.importKey("raw", theirs, { name: "ECDH", namedCurve: "P-256" }, false, []);
  const shared = new Uint8Array(await crypto.subtle.deriveBits({ name: "ECDH", public: other }, pair.privateKey, 256));
  const secret = await hkdf(bytes(device.auth), shared, join(text("WebPush: info\0"), theirs, mine), 32);
  const key = await crypto.subtle.importKey("raw", await hkdf(salt, secret, text("Content-Encoding: aes128gcm\0"), 16), "AES-GCM", false, ["encrypt"]);
  const nonce = await hkdf(salt, secret, text("Content-Encoding: nonce\0"), 12);
  // One record, closed by the byte 2.
  const sealed = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, key, join(text(message), Uint8Array.of(2))));
  return join(salt, Uint8Array.of(0, 0, 16, 0), Uint8Array.of(mine.length), mine, sealed);
}

export async function signature(endpoint: string, keys: Keys, subject: string): Promise<string> {
  const part = (x: unknown) => b64url(text(JSON.stringify(x)));
  const body = part({ typ: "JWT", alg: "ES256" }) + "." +
    part({ aud: new URL(endpoint).origin, exp: Math.floor(Date.now() / 1000) + 12 * 3600, sub: subject });
  const key = await crypto.subtle.importKey("jwk", keys.private_key, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, text(body)));
  return `vapid t=${body}.${b64url(sig)}, k=${keys.public_key}`;
}

/** The push service's answer: 201 is sent; 404 and 410 mean the device no longer wants them. */
export async function send(message: string, device: Device, keys: Keys, subject: string): Promise<number> {
  const res = await fetch(device.endpoint, {
    method: "POST",
    headers: {
      Authorization: await signature(device.endpoint, keys, subject),
      "Content-Encoding": "aes128gcm", "Content-Type": "application/octet-stream", TTL: "86400", Urgency: "high",
    },
    body: await seal(message, device),
  });
  await res.body?.cancel();
  return res.status;
}

/** What the notification says. The sheikh's colour reviews come through the same table and open their own page. */
export function words(note: { kind: string; message: string; device: string | null }) {
  const review = note.device === "tajweed-review";
  const said = note.message.replace(/\s+/g, " ").trim();
  return {
    title: review ? "وصلت مراجعة التجويد" : note.kind === "problem" ? "مشكلة جديدة في وقار" : "اقتراح جديد لوقار",
    body: said.length > 160 ? said.slice(0, 159) + "…" : said,
    url: review ? "/tajweed-notes/" : "/#notes",
  };
}
