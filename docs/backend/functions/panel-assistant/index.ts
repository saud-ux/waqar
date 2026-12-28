// D267 (owner, 2026-12-28): «أقول له التغيير ويسويه». The panel's assistant: the owner writes a change in words and
// Claude proposes edits to the settings the apps read (public.app_config).
//
// This function is only the door to the Claude API, one turn per call. The tools run in the panel page, on the
// owner's drafts, with the same checks the apps apply; nothing is saved until the owner presses «انشر», and that write
// goes straight from the page to Supabase under the owner's own sign-in. So this function reads no settings and writes
// none: a mistake here cannot change the apps.
//
// Who may call it: only the owner's account (public.is_waqar_owner(), asked with the caller's own sign-in).
// The instructions and the tools are fixed here (guide.ts), so the page can send only the conversation.
//
// Project secrets, added by the owner in Supabase (never in the page, the repository or a chat):
//   ANTHROPIC_API_KEY   the key from the Claude Console
//   ASSISTANT_MODEL     optional: the id of the model used until the owner picks another in the page
//   ASSISTANT_DAY_TURNS optional, turns a day; 150 without it
// Until the key exists it answers {error:"not_configured"}. A monthly limit in the Claude Console is the real
// ceiling on cost; the daily count here only stops a runaway page.
import Anthropic from "npm:@anthropic-ai/sdk@1.25.0";
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { GUIDE, TOOLS } from "./guide.ts";

const MAX_BODY = 1_500_000;
const MAX_MESSAGES = 60;
const EFFORTS = ["low", "medium", "high", "xhigh", "max"] as const;
type Effort = typeof EFFORTS[number];
/** The kinds of model the page offers, the one to start with first. */
const KINDS = ["opus", "sonnet", "haiku", "fable"];
const CORS = {
  "Access-Control-Allow-Origin": Deno.env.get("PANEL_ORIGIN") ?? "https://waqar-panel-72k9.netlify.app",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  Vary: "Origin",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

/** The conversation as the page keeps it: user and assistant turns only, so no one can slip in other instructions. */
export function conversation(value: unknown): Anthropic.Beta.BetaMessageParam[] | null {
  if (!Array.isArray(value) || value.length === 0 || value.length > MAX_MESSAGES) return null;
  const ok = value.every((m) =>
    m && typeof m === "object" && (m.role === "user" || m.role === "assistant") &&
    (typeof m.content === "string" ? m.content.length > 0 : Array.isArray(m.content) && m.content.length > 0)
  );
  return ok && value[0].role === "user" && value[value.length - 1].role === "user" ? value : null;
}

export interface Choice { id: string; name: string; kind: string; efforts: Effort[] }
let known: { at: number; choices: Choice[] } | null = null;

/** The newest model of each kind this key can use, as the API lists them now, so a new one shows here by itself. */
export async function choices(client: Anthropic): Promise<Choice[]> {
  if (known && Date.now() - known.at < 3_600_000) return known.choices;
  const newest = new Map<string, { made: string; choice: Choice }>();
  for await (const m of client.models.list({ limit: 100 })) {
    const kind = KINDS.find((k) => k === m.line), effort = m.capabilities?.effort;
    if (!kind || !effort?.supported || m.lifecycle !== "active") continue;
    if ((newest.get(kind)?.made ?? "") >= m.created_at) continue;
    newest.set(kind, { made: m.created_at, choice: { id: m.id, name: m.display_name, kind, efforts: EFFORTS.filter((e) => effort[e]?.supported) } });
  }
  known = { at: Date.now(), choices: KINDS.flatMap((k) => newest.get(k)?.choice ?? []) };
  return known.choices;
}

/** What went wrong, as a word the page knows. The API's own message is logged, never sent. */
export function reason(error: unknown): string {
  if (error instanceof Anthropic.AuthenticationError || error instanceof Anthropic.PermissionDeniedError) return "bad_key";
  if (error instanceof Anthropic.RateLimitError) return "busy_or_limit";
  if (error instanceof Anthropic.NotFoundError) return "bad_model";
  if (error instanceof Anthropic.APIError) return error.status === 402 ? "no_credit" : error.status === 400 ? "bad_turn" : "busy";
  return "busy";
}

export async function handle(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "method" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
    auth: { persistSession: false },
  });
  const { data: owner, error: refused } = await caller.rpc("is_waqar_owner");
  if (refused || owner !== true) return json({ error: "not_allowed" }, 403);

  const apiKey = Deno.env.get("ANTHROPIC_API_KEY")?.trim(), own = Deno.env.get("ASSISTANT_MODEL")?.trim();
  if (!apiKey) return json({ error: "not_configured" }, 503);
  const client = new Anthropic({ apiKey, maxRetries: 2, timeout: 120_000 });

  const text = await req.text();
  if (text.length > MAX_BODY) return json({ error: "too_long" }, 413);
  let asked: { messages?: unknown; model?: unknown; effort?: unknown; list?: unknown } = {};
  try {
    asked = JSON.parse(text) ?? {};
  } catch { /* not JSON */ }
  const messages = conversation(asked.messages);
  if (!messages && asked.list !== true) return json({ error: "bad_request" }, 400);

  // Only a model of the list is used, whatever the page sends; one that is no longer there gives way to the first.
  let model = own, effort: Effort = EFFORTS.find((e) => e === asked.effort) ?? "medium";
  if (!messages || !model || (typeof asked.model === "string" && asked.model !== model)) {
    try {
      const all = await choices(client);
      if (!messages) return json({ models: all, model: own ?? all[0]?.id ?? null, effort: "medium" });
      const chosen = all.find((c) => c.id === asked.model) ?? all.find((c) => c.id === own) ?? all[0];
      if (!chosen) return json({ error: "bad_model" }, 503);
      model = chosen.id;
      if (!chosen.efforts.includes(effort)) effort = "medium";
    } catch (error) {
      console.error("panel-assistant: the list of models failed:", error instanceof Anthropic.APIError ? `${error.status} ${error.type ?? ""}` : String(error));
      return json({ error: reason(error) }, 502);
    }
  }

  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const limit = Number(Deno.env.get("ASSISTANT_DAY_TURNS")) || 150;
  const { data: turns, error: uncounted } = await admin.rpc("assistant_turn", { day_limit: limit });
  if (uncounted) {
    console.error("panel-assistant: the daily count failed:", uncounted.message);
    return json({ error: "not_configured" }, 503);
  }
  if (turns === null) return json({ error: "day_limit" }, 429);

  // An answer can take a while, and a silent connection may be closed on the way: the page gets one line of JSON for
  // each thing that happens, and an empty beat between them.
  const aborted = new AbortController();
  const encoder = new TextEncoder();
  const body = new ReadableStream<Uint8Array>({
    async start(out) {
      let open = true;
      const send = (line: unknown) => {
        if (!open) return;
        try { out.enqueue(encoder.encode(JSON.stringify(line) + "\n")); } catch { open = false; }
      };
      const beat = setInterval(() => send({ t: "beat" }), 8_000);
      try {
        const message = await turn(client, model!, effort, messages, aborted.signal, send);
        const u = message.usage;
        await admin.rpc("assistant_spent", {
          tokens_in: u.input_tokens + (u.cache_creation_input_tokens ?? 0) + (u.cache_read_input_tokens ?? 0),
          tokens_out: u.output_tokens,
        });
        send({ t: "message", stop: message.stop_reason, content: message.content });
      } catch (error) {
        console.error("panel-assistant:", error instanceof Anthropic.APIError ? `${error.status} ${error.type ?? ""} ${error.message}` : String(error));
        send({ t: "error", error: reason(error) });
      } finally {
        clearInterval(beat);
        if (open) out.close();
        open = false;
      }
    },
    cancel() { aborted.abort(); },
  });
  return new Response(body, { headers: { ...CORS, "Content-Type": "application/x-ndjson; charset=utf-8", "Cache-Control": "no-store" } });
}

/** One answer of the model, its text passed on as it is written. Asked again once when a tool's input arrived broken. */
async function turn(
  client: Anthropic, model: string, effort: Effort, messages: Anthropic.Beta.BetaMessageParam[], signal: AbortSignal,
  send: (line: unknown) => void,
): Promise<Anthropic.Beta.BetaMessage> {
  for (let attempt = 0; ; attempt++) {
    const stream = client.beta.messages.stream({
      model,
      max_tokens: 32_000,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      output_config: { effort },
      // The instructions and the tools never change between calls, so they are read from the cache.
      system: [{ type: "text", text: GUIDE, cache_control: { type: "ephemeral" } }],
      cache_control: { type: "ephemeral" },
      tools: TOOLS,
      messages,
    }, { signal });
    stream.on("text", (delta) => send({ t: "text", text: delta }));
    try {
      return await stream.finalMessage();
    } catch (error) {
      if (error instanceof Anthropic.APIError || signal.aborted || attempt >= 1) throw error;
      send({ t: "again" });
    }
  }
}

if (import.meta.main) Deno.serve(handle);
