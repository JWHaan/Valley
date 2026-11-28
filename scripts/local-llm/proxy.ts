// Auth proxy in front of Ollama, for BridgeWord's translate Edge Function.
// The Cloudflare tunnel points here, never at Ollama directly, so the public URL only exposes
// non-streaming /api/chat on one pinned model, and only to callers holding the shared token.
// Started by start.sh; run by hand with:
//   BRIDGEWORD_LLM_TOKEN=... deno run --allow-net --allow-env scripts/local-llm/proxy.ts

const token = Deno.env.get("BRIDGEWORD_LLM_TOKEN") ?? "";
const model = Deno.env.get("BRIDGEWORD_LLM_MODEL") ?? "gemma4:e4b";
const upstream = Deno.env.get("BRIDGEWORD_OLLAMA_URL") ?? "http://127.0.0.1:11434";
const port = Number(Deno.env.get("BRIDGEWORD_PROXY_PORT") ?? 8788);

if (token.length < 32) {
  console.error("BRIDGEWORD_LLM_TOKEN must be set (32+ chars).");
  Deno.exit(1);
}

const expected = new TextEncoder().encode(`Bearer ${token}`);

function authorized(header: string | null): boolean {
  const given = new TextEncoder().encode(header ?? "");
  let diff = given.length ^ expected.length;
  for (let i = 0; i < Math.max(given.length, expected.length); i++) diff |= (given[i] ?? 0) ^ (expected[i] ?? 0);
  return diff === 0;
}

Deno.serve({ hostname: "127.0.0.1", port }, async (req) => {
  const { pathname } = new URL(req.url);
  if (req.method === "GET" && pathname === "/health") return new Response("ok");
  if (req.method !== "POST" || pathname !== "/api/chat") return new Response("not found", { status: 404 });
  if (!authorized(req.headers.get("authorization"))) return new Response("unauthorized", { status: 401 });

  const raw = await req.text();
  if (raw.length > 64_000) return new Response("too large", { status: 413 });
  let body: Record<string, unknown>;
  try {
    body = JSON.parse(raw);
  } catch {
    return new Response("bad json", { status: 400 });
  }

  // Forward only the fields a translation needs; the model is pinned here, not chosen by the caller.
  const forwarded = {
    model,
    stream: false,
    messages: body.messages,
    format: body.format,
    options: body.options,
    think: body.think,
    keep_alive: body.keep_alive ?? -1,
  };

  const started = Date.now();
  try {
    const res = await fetch(`${upstream}/api/chat`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(forwarded),
      signal: AbortSignal.timeout(60_000),
    });
    console.log(`${new Date().toISOString()} chat ${res.status} ${Date.now() - started}ms`);
    return new Response(res.body, { status: res.status, headers: { "Content-Type": "application/json" } });
  } catch (error) {
    console.error(`${new Date().toISOString()} chat failed after ${Date.now() - started}ms: ${error}`);
    return new Response("ollama unreachable", { status: 502 });
  }
});

console.log(`BridgeWord LLM proxy on http://127.0.0.1:${port} -> ${upstream} (${model})`);
