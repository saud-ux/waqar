// D278 (owner, 2026-12-29): a new note in public.feedback → a notification on the owner's devices from «لوحة وقار».
//
// Deployed with verify_jwt off, because the database's trigger calls it with no sign-in. What an outsider can do with it:
// read the public signing key (it is public), or name a note's number, which announces that note to the owner once if it is
// new and was not announced (feedback_take); no answer says anything about a note.
//   GET            → { key } the panel's public key; it is made the first time.
//   POST { id }    → announces the note.
//   POST { test }  → a try-out to the owner's devices; only for the owner's own sign-in.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { type Device, type Keys, makeKeys, send, words } from "./webpush.ts";

const SUBJECT = "https://waqar-panel-72k9.netlify.app";
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

async function keys(): Promise<Keys> {
  const read = async () => (await admin.from("push_keys").select("public_key, private_key").eq("id", 1).maybeSingle()).data as Keys | null;
  const kept = await read();
  if (kept) return kept;
  // Two first calls at once: the first row stays.
  await admin.from("push_keys").upsert({ id: 1, ...(await makeKeys()) }, { onConflict: "id", ignoreDuplicates: true });
  const made = await read();
  if (!made) throw new Error("no keys");
  return made;
}

async function announce(message: string): Promise<number> {
  const { data } = await admin.from("owner_push").select("endpoint, p256dh, auth").limit(20);
  const devices = (data ?? []) as Device[], own = devices.length ? await keys() : null;
  let sent = 0;
  await Promise.all(devices.map(async (d) => {
    try {
      const status = await send(message, d, own!, SUBJECT);
      if (status === 404 || status === 410) await admin.from("owner_push").delete().eq("endpoint", d.endpoint);
      else if (status < 300) sent++;
      else console.warn("feedback-notify: push service answered", status);
    } catch (e) {
      console.warn("feedback-notify:", String(e));
    }
  }));
  return sent;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    if (req.method === "GET") return json({ key: (await keys()).public_key });
    if (req.method !== "POST") return json({ error: "method" }, 405);
    const asked = await req.json().catch(() => null) as { id?: unknown; test?: unknown } | null;
    if (asked?.test === true) {
      const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
        global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } }, auth: { persistSession: false },
      });
      const { data: owner } = await caller.rpc("is_waqar_owner");
      if (owner !== true) return json({ error: "not_allowed" }, 403);
      return json({ sent: await announce(JSON.stringify({ title: "لوحة وقار", body: "التنبيهات تعمل. ستصلك هنا كل ملاحظة جديدة.", url: "/#notes" })) });
    }
    const id = Number(asked?.id);
    if (!Number.isSafeInteger(id) || id <= 0) return json({ error: "bad_request" }, 400);
    const { data } = await admin.rpc("feedback_take", { note: id });
    const note = Array.isArray(data) ? data[0] : null;
    if (note) await announce(JSON.stringify({ ...words(note), tag: "note-" + id }));
    return json({ ok: true });
  } catch (e) {
    console.error("feedback-notify:", String(e));
    return json({ error: "server" }, 500);
  }
});
