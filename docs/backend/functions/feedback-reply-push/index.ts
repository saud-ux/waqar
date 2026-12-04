// D184 (owner, 2026-12-03): sends «رد فريق وقار» to the phone that sent a note, through Apple's
// push service. Called by the owner's board right after a reply is saved.
//
// Who may call it: only someone who can read the note under the table's row rules, which is the
// owner alone. The note is read with the caller's own sign-in; the phone's notification address
// (public.feedback_push) is then read with the service role, which nothing else exposes.
//
// Needs the project secrets APNS_KEY_ID and APNS_PRIVATE_KEY (the .p8 key from Apple Developer,
// added by the owner in Supabase). Until they exist it answers {sent:false, reason:"not_configured"}
// and the reply still shows in «ملاحظاتي».
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const TEAM_ID = Deno.env.get("APNS_TEAM_ID") ?? "N2KXQ7MVY3";
const TOPIC = "com.saudux.waqar";
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

// Why a push was not sent, also written to the function's log (no secret or token in it), so a
// failure on the board can be traced without guessing.
function notSent(why: Record<string, unknown>) {
  console.warn("feedback-reply-push not sent:", JSON.stringify(why));
  return json({ sent: false, ...why });
}

function b64url(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// The .p8 key as pasted into the project secret. A phone paste can bring the file name, quotes or
// other text around it, or the whole file base64-encoded once more; only the key itself is kept.
// An Apple P-256 key is a PKCS#8 block that always starts "MIG". The error, if any, describes the
// pasted text's shape only, never its content.
function keyBytes(p8: string): Uint8Array {
  let flat = p8.replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  if (/^LS0tLS1/.test(flat)) {
    try { flat = atob(flat).replace(/-----[^-]+-----/g, "").replace(/\s+/g, ""); } catch { /* keep as is */ }
  }
  const key = flat.match(/MIG[A-Za-z0-9+/]{150,}={0,2}/)?.[0];
  if (!key) {
    const other = flat.replace(/[A-Za-z0-9+/=]/g, "").length;
    throw new Error(`no key block in the secret: ${flat.length} characters without spaces, ${other} of them not base64, ` +
      `${p8.includes("BEGIN") ? "with" : "without"} a BEGIN line`);
  }
  return Uint8Array.from(atob(key), (c) => c.charCodeAt(0));
}

async function providerToken(keyId: string, p8: string): Promise<string> {
  const der = keyBytes(p8);
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const head = b64url(JSON.stringify({ alg: "ES256", kid: keyId }));
  const claims = b64url(JSON.stringify({ iss: TEAM_ID, iat: Math.floor(Date.now() / 1000) }));
  // WebCrypto signs ECDSA as raw r||s, which is what ES256 expects.
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(`${head}.${claims}`));
  return `${head}.${claims}.${b64url(new Uint8Array(sig))}`;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "method" }, 405);

  let id: number;
  try {
    id = Number((await req.json()).id);
  } catch {
    return json({ error: "bad_request" }, 400);
  }
  if (!Number.isInteger(id) || id <= 0) return json({ error: "bad_request" }, 400);

  const url = Deno.env.get("SUPABASE_URL")!;
  const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
    auth: { persistSession: false },
  });
  const { data: note, error } = await caller.from("feedback").select("id, client_ref, reply").eq("id", id).maybeSingle();
  if (error || !note) return json({ error: "not_allowed" }, 403);
  if (!note.reply) return notSent({ reason: "no_reply" });
  if (!note.client_ref) return notSent({ reason: "no_token" });

  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const { data: push } = await admin.from("feedback_push").select("token").eq("client_ref", note.client_ref).maybeSingle();
  if (!push?.token) return notSent({ reason: "no_token" });

  const keyId = Deno.env.get("APNS_KEY_ID"), p8 = Deno.env.get("APNS_PRIVATE_KEY");
  if (!keyId || !p8) return notSent({ reason: "not_configured" });
  let bearer: string;
  try {
    bearer = await providerToken(keyId.trim(), p8);
  } catch (e) {
    return notSent({ reason: "bad_key", detail: String(e) });
  }

  const reply: string = note.reply;
  const body = reply.length > 200 ? reply.slice(0, 199) + "…" : reply;
  const payload = {
    aps: { alert: { title: "رد فريق وقار", body }, sound: "default", "thread-id": "waqar-feedback" },
    waqar_feedback_ref: note.client_ref,
  };
  let res: Response;
  try {
    res = await fetch(`https://api.push.apple.com/3/device/${push.token}`, {
      method: "POST",
      headers: {
        authorization: `bearer ${bearer}`,
        "apns-topic": TOPIC,
        "apns-push-type": "alert",
        "apns-priority": "10",
        "content-type": "application/json",
      },
      body: JSON.stringify(payload),
    });
  } catch (e) {
    return notSent({ reason: "apns_unreachable", detail: String(e) });
  }
  if (res.ok) return json({ sent: true });
  const detail = await res.json().catch(() => ({}));
  const why = (detail as { reason?: string }).reason ?? "";
  if (res.status === 410 || why === "BadDeviceToken" || why === "Unregistered") {
    await admin.from("feedback_push").delete().eq("client_ref", note.client_ref);
    return notSent({ reason: "unregistered", status: res.status, detail: why });
  }
  return notSent({ reason: "apns", status: res.status, detail: why });
});
