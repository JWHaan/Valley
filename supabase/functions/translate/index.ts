// Supabase Edge Function: translate
// Owner: Kynaston.
//
// POST /translate           { text, source_lang, target_langs: string[] }
//                       ->  { translations: Record<string, string>, model: string }
// POST /translate/register  { url }   header x-bridge-token: <LOCAL_LLM_TOKEN>   ->  { ok: true }
//
// Translation runs on an open-weights model (Gemma 4 via Ollama, both open source) on a team
// laptop, reached through a Cloudflare quick tunnel, so no third-party API key is needed.
// `scripts/local-llm/start.sh` starts the model, proxy and tunnel and calls /register with the
// tunnel URL, which is stored in public.llm_endpoint (service role only).
//
// Deploy:
//   supabase functions deploy translate --no-verify-jwt
//   (the app sends the publishable key, which is not a JWT; with Verify JWT on, calls 401)
// Secrets:
//   LOCAL_LLM_TOKEN   shared secret with the laptop proxy (start.sh keeps a copy in ~/.config/bridgeword)
//   LOCAL_LLM_MODEL   optional, defaults to gemma4:e4b (the proxy pins the model anyway)
//   LOCAL_LLM_URL     optional fixed URL instead of the registered one
//   OPENAI_API_KEY    optional hosted fallback, tried only if the local model fails or is not set up
//                     (OPENAI_MODEL defaults to gpt-4o-mini; OPENAI_BASE_URL for any OpenAI-compatible API)

const LANG_NAMES: Record<string, string> = {
  "en": "English",
  "zh-Hans": "Simplified Chinese",
  "ms": "Malay (Bahasa Melayu)",
  "ta": "Tamil",
};

const SYSTEM_PROMPT = `You translate short reflections posted in a Christian Bible study group.
Translate faithfully and naturally, keeping the writer's warm, personal tone.
Preserve theological terms accurately and use the wording Christians in Singapore and Malaysia use, e.g.
恩典 = grace, 称义 = justified, 平安 = peace, 救恩 = salvation, 圣灵 = Holy Spirit, 祷告 = prayer.
In Chinese use 神 (not 上帝) and 祂 for God. In Malay use "Tuhan" for God.
Keep Bible references (e.g. "Romans 8:28") as references, localising the book name.
Write Bible figures as that language's Bible does, whatever the source language: John/Juan is
Yohanes in Malay, யோவான் in Tamil, 约翰 in Chinese; Peter/Pedro is Petrus, பேதுரு, 彼得.
Keep other people's names as they are.
Do not add commentary. Reply ONLY with a JSON object mapping each requested language code to its translation.`;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "POST only" }, 405);
  if (new URL(req.url).pathname.endsWith("/register")) return await register(req);

  let payload: { text?: string; source_lang?: string; target_langs?: string[] };
  try {
    payload = await req.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }

  const text = (payload.text ?? "").trim();
  const source = payload.source_lang ?? "en";
  const targets = [...new Set(payload.target_langs ?? [])].filter((l) => l !== source && LANG_NAMES[l]);

  if (!text) return json({ error: "text is required" }, 400);
  if (targets.length === 0) return json({ translations: {} });

  const userPrompt = `Source language: ${LANG_NAMES[source] ?? source} (${source})
Target languages: ${targets.map((l) => `${l} = ${LANG_NAMES[l]}`).join(", ")}
Return JSON with exactly these keys: ${JSON.stringify(targets)}

Text:
${text}`;

  const providers = await availableProviders();
  if (providers.length === 0) {
    return json({ error: "No translation model configured (run scripts/local-llm/start.sh)" }, 500);
  }

  for (const provider of providers) {
    try {
      const { parsed, model } = await provider(userPrompt, targets);
      const translations: Record<string, string> = {};
      for (const lang of targets) {
        const value = parsed[lang];
        if (typeof value === "string" && value.trim()) translations[lang] = value.trim();
      }
      if (Object.keys(translations).length === 0) throw new Error(`${model} returned no translations`);
      return json({ translations, model });
    } catch (error) {
      console.error("translate provider failed:", String(error));
    }
  }
  return json({ error: "Translation provider failed" }, 502);
});

// ---------------------------------------------------------------- providers

type Provider = (userPrompt: string, targets: string[]) => Promise<{ parsed: Record<string, unknown>; model: string }>;

async function availableProviders(): Promise<Provider[]> {
  const providers: Provider[] = [];
  const token = Deno.env.get("LOCAL_LLM_TOKEN");
  const localUrl = token ? await localModelUrl() : null;
  if (token && localUrl) providers.push((prompt, targets) => callLocal(localUrl, token, prompt, targets));
  const openAIKey = Deno.env.get("OPENAI_API_KEY");
  if (openAIKey) providers.push((prompt) => callOpenAI(openAIKey, prompt));
  return providers;
}

/**
 * Ollama's native chat API, behind the laptop proxy. No `format` field: Ollama's Apple Silicon
 * (nvfp4) builds of Gemma 4 answer 501 "structured output is unavailable" to it. The prompt asks
 * for the JSON instead, and parseJSONObject strips the code fences the model sometimes adds.
 */
async function callLocal(baseUrl: string, token: string, userPrompt: string, targets: string[]) {
  const res = await fetch(`${baseUrl.replace(/\/+$/, "")}/api/chat`, {
    method: "POST",
    headers: { "Authorization": `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      model: Deno.env.get("LOCAL_LLM_MODEL") ?? "gemma4:e4b",
      stream: false,
      think: false, // Gemma 4 thinks by default; that only adds latency here
      keep_alive: -1,
      options: { temperature: 0.2 },
      messages: [
        { role: "system", content: SYSTEM_PROMPT },
        { role: "user", content: userPrompt },
      ],
    }),
    signal: AbortSignal.timeout(30_000),
  });
  if (!res.ok) throw new Error(`local model ${res.status}: ${(await res.text()).slice(0, 300)}`);
  const body = await res.json();
  const parsed = parseJSONObject(body.message?.content ?? "");
  // One target but the model picked its own key (e.g. {"translation": "..."}): take the lone value.
  if (targets.length === 1 && typeof parsed[targets[0]] !== "string") {
    const values = Object.values(parsed).filter((v) => typeof v === "string");
    if (values.length === 1) parsed[targets[0]] = values[0];
  }
  return { parsed, model: String(body.model ?? "local") };
}

async function callOpenAI(apiKey: string, userPrompt: string) {
  const base = (Deno.env.get("OPENAI_BASE_URL") ?? "https://api.openai.com/v1").replace(/\/+$/, "");
  const model = Deno.env.get("OPENAI_MODEL") ?? "gpt-4o-mini";
  const res = await fetch(`${base}/chat/completions`, {
    method: "POST",
    headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      model,
      temperature: 0.2,
      response_format: { type: "json_object" },
      messages: [
        { role: "system", content: SYSTEM_PROMPT },
        { role: "user", content: userPrompt },
      ],
    }),
    signal: AbortSignal.timeout(30_000),
  });
  if (!res.ok) throw new Error(`openai ${res.status}: ${(await res.text()).slice(0, 300)}`);
  const completion = await res.json();
  return { parsed: parseJSONObject(completion.choices?.[0]?.message?.content ?? ""), model };
}

/** Tolerates code fences or stray text around the JSON object. */
function parseJSONObject(raw: string): Record<string, unknown> {
  const start = raw.indexOf("{");
  const end = raw.lastIndexOf("}");
  if (start < 0 || end <= start) throw new Error(`non-JSON reply: ${raw.slice(0, 200)}`);
  const value = JSON.parse(raw.slice(start, end + 1));
  if (typeof value !== "object" || value === null || Array.isArray(value)) throw new Error("reply is not an object");
  return value as Record<string, unknown>;
}

// ---------------------------------------------------------------- laptop endpoint registry

let cachedUrl: { url: string | null; at: number } | null = null;

async function localModelUrl(): Promise<string | null> {
  const fixed = Deno.env.get("LOCAL_LLM_URL");
  if (fixed) return fixed;
  if (cachedUrl && Date.now() - cachedUrl.at < 15_000) return cachedUrl.url;
  try {
    const res = await fetch(`${Deno.env.get("SUPABASE_URL")}/rest/v1/llm_endpoint?id=eq.1&select=url`, {
      headers: serviceHeaders(),
    });
    if (!res.ok) throw new Error(`${res.status} ${await res.text()}`);
    const rows = await res.json();
    cachedUrl = { url: rows[0]?.url ?? null, at: Date.now() };
  } catch (error) {
    console.error("llm_endpoint lookup failed:", String(error));
    cachedUrl = { url: null, at: Date.now() };
  }
  return cachedUrl.url;
}

async function register(req: Request) {
  const token = Deno.env.get("LOCAL_LLM_TOKEN");
  if (!token) return json({ error: "LOCAL_LLM_TOKEN is not set" }, 500);
  if (!timingSafeEqual(req.headers.get("x-bridge-token") ?? "", token)) return json({ error: "unauthorized" }, 401);

  let url: URL;
  try {
    url = new URL(String((await req.json()).url));
  } catch {
    return json({ error: "body must be { url }" }, 400);
  }
  if (url.protocol !== "https:") return json({ error: "url must be https" }, 400);

  const res = await fetch(`${Deno.env.get("SUPABASE_URL")}/rest/v1/llm_endpoint?on_conflict=id`, {
    method: "POST",
    headers: { ...serviceHeaders(), "Content-Type": "application/json", "Prefer": "resolution=merge-duplicates,return=minimal" },
    body: JSON.stringify({ id: 1, url: url.origin, updated_at: new Date().toISOString() }),
  });
  if (!res.ok) {
    const detail = await res.text();
    console.error("llm_endpoint upsert failed:", res.status, detail);
    return json({ error: "could not save url", status: res.status }, 502);
  }
  cachedUrl = { url: url.origin, at: Date.now() };
  return json({ ok: true });
}

function serviceHeaders(): Record<string, string> {
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  // Legacy service-role keys are JWTs and also go in Authorization; new sb_secret_ keys go in apikey only.
  return key.startsWith("eyJ") ? { apikey: key, Authorization: `Bearer ${key}` } : { apikey: key };
}

function timingSafeEqual(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}
