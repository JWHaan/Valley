// Supabase Edge Function: translate
// Owner: Kynaston.
//
// POST { text: string, source_lang: string, target_langs: string[] }
//  ->  { translations: Record<string, string> }
//
// Deploy:
//   supabase functions deploy translate
//   supabase secrets set OPENAI_API_KEY=sk-...        (never put this in the iOS app)
// Optional: OPENAI_MODEL (defaults to gpt-4o-mini).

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

  const apiKey = Deno.env.get("OPENAI_API_KEY");
  if (!apiKey) return json({ error: "OPENAI_API_KEY is not set" }, 500);

  const userPrompt = `Source language: ${LANG_NAMES[source] ?? source} (${source})
Target languages: ${targets.map((l) => `${l} = ${LANG_NAMES[l]}`).join(", ")}
Return JSON with exactly these keys: ${JSON.stringify(targets)}

Text:
${text}`;

  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      model: Deno.env.get("OPENAI_MODEL") ?? "gpt-4o-mini",
      temperature: 0.2,
      response_format: { type: "json_object" },
      messages: [
        { role: "system", content: SYSTEM_PROMPT },
        { role: "user", content: userPrompt },
      ],
    }),
  });

  if (!res.ok) {
    const detail = await res.text();
    console.error("LLM error", res.status, detail);
    return json({ error: "Translation provider failed", status: res.status }, 502);
  }

  const completion = await res.json();
  let parsed: Record<string, unknown> = {};
  try {
    parsed = JSON.parse(completion.choices?.[0]?.message?.content ?? "{}");
  } catch {
    return json({ error: "Provider returned non-JSON" }, 502);
  }

  const translations: Record<string, string> = {};
  for (const lang of targets) {
    const value = parsed[lang];
    if (typeof value === "string" && value.trim()) translations[lang] = value.trim();
  }
  return json({ translations });
});
