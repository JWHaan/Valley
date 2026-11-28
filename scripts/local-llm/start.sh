#!/usr/bin/env bash
# BridgeWord translation backend on this Mac — open source, no third-party API key.
#
#   Ollama (Gemma 4)  <-  proxy.ts (token check)  <-  Cloudflare quick tunnel  <-  translate Edge Function
#
# Starts all three, registers the tunnel URL with the Edge Function, sends a warm-up translation,
# then keeps them running (restarting the proxy or tunnel if either dies). Keeps the Mac awake.
# Ctrl-C stops everything it started.
#
# One-time setup: brew install ollama cloudflared deno
# The shared token lives in ~/.config/bridgeword/llm-token and must match the LOCAL_LLM_TOKEN
# secret on the Supabase project (Edge Functions → Secrets).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
MODEL="${BRIDGEWORD_LLM_MODEL:-gemma4:e4b}"
PORT="${BRIDGEWORD_PROXY_PORT:-8788}"
TOKEN_FILE="${BRIDGEWORD_LLM_TOKEN_FILE:-$HOME/.config/bridgeword/llm-token}"
LOG_DIR="${TMPDIR:-/tmp}/bridgeword-llm"
mkdir -p "$LOG_DIR"

for tool in ollama cloudflared deno curl; do
  command -v "$tool" >/dev/null || { echo "Missing $tool — run: brew install ollama cloudflared deno"; exit 1; }
done

# Supabase project URL: $SUPABASE_URL, else the one in the app's (gitignored) AppKey.swift.
SUPABASE_URL="${SUPABASE_URL:-$(sed -n 's/.*supabaseURL *= *"\([^"]*\)".*/\1/p' "$REPO/Valley/AppKey.swift" 2>/dev/null | head -1)}"
[[ "$SUPABASE_URL" == https://*.supabase.co ]] || { echo "Set SUPABASE_URL (or fill in Valley/AppKey.swift)."; exit 1; }
FUNCTION_URL="$SUPABASE_URL/functions/v1/translate"

if [[ ! -s "$TOKEN_FILE" ]]; then
  mkdir -p "$(dirname "$TOKEN_FILE")"
  (umask 077; openssl rand -hex 32 > "$TOKEN_FILE")
  echo "Created a new token at $TOKEN_FILE."
  echo "Set it as the LOCAL_LLM_TOKEN secret on Supabase (Edge Functions → Secrets), then re-run."
  exit 1
fi
TOKEN="$(tr -d '[:space:]' < "$TOKEN_FILE")"

OLLAMA_PID="" PROXY_PID="" TUNNEL_PID="" TUNNEL_URL=""
cleanup() {
  trap - EXIT INT TERM
  echo; echo "Stopping…"
  for pid in "$TUNNEL_PID" "$PROXY_PID" "$OLLAMA_PID"; do [[ -n "$pid" ]] && kill "$pid" 2>/dev/null || true; done
}
trap cleanup EXIT INT TERM

wait_for() { # url, seconds, [extra curl args…]
  local url="$1" secs="$2"; shift 2
  for _ in $(seq 1 "$secs"); do curl -fsS -o /dev/null --max-time 3 "$@" "$url" 2>/dev/null && return 0; sleep 1; done
  return 1
}

# 1. Ollama
if ! curl -fsS -o /dev/null --max-time 2 http://127.0.0.1:11434/api/version; then
  echo "Starting Ollama…"
  OLLAMA_HOST=127.0.0.1:11434 OLLAMA_KEEP_ALIVE=-1 OLLAMA_FLASH_ATTENTION=1 OLLAMA_KV_CACHE_TYPE=q8_0 \
    ollama serve > "$LOG_DIR/ollama.log" 2>&1 &
  OLLAMA_PID=$!
  wait_for http://127.0.0.1:11434/api/version 30 || { echo "Ollama didn't start; see $LOG_DIR/ollama.log"; exit 1; }
fi
ollama show "$MODEL" >/dev/null 2>&1 || { echo "Downloading $MODEL…"; ollama pull "$MODEL"; }

start_proxy() {
  BRIDGEWORD_LLM_TOKEN="$TOKEN" BRIDGEWORD_LLM_MODEL="$MODEL" BRIDGEWORD_PROXY_PORT="$PORT" \
    deno run --allow-net --allow-env "$HERE/proxy.ts" >> "$LOG_DIR/proxy.log" 2>&1 &
  PROXY_PID=$!
  wait_for "http://127.0.0.1:$PORT/health" 15 || { echo "Proxy didn't start; see $LOG_DIR/proxy.log"; exit 1; }
}

start_tunnel() {
  : > "$LOG_DIR/tunnel.log"
  cloudflared tunnel --no-autoupdate --url "http://127.0.0.1:$PORT" > "$LOG_DIR/tunnel.log" 2>&1 &
  TUNNEL_PID=$!
  TUNNEL_URL=""
  for _ in $(seq 1 45); do
    TUNNEL_URL="$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$LOG_DIR/tunnel.log" | head -1 || true)"
    [[ -n "$TUNNEL_URL" ]] && break
    sleep 1
  done
  [[ -n "$TUNNEL_URL" ]] || { echo "Tunnel didn't come up; see $LOG_DIR/tunnel.log"; return 1; }
  # Ask Cloudflare's DNS directly: a brand-new trycloudflare hostname can take a minute or more to
  # resolve through the local network's resolver (it caches the first NXDOMAIN), even though it is
  # already live. The Edge Function resolves it on Supabase's side, so this only affects this check.
  wait_for "$TUNNEL_URL/health" 45 --doh-url https://1.1.1.1/dns-query \
    || { echo "Tunnel URL not reachable yet; see $LOG_DIR/tunnel.log"; return 1; }
  register
}

register() {
  local status
  status="$(curl -sS -o "$LOG_DIR/register.json" -w '%{http_code}' --max-time 20 -X POST "$FUNCTION_URL/register" \
    -H "Content-Type: application/json" -H "x-bridge-token: $TOKEN" \
    -d "{\"url\":\"$TUNNEL_URL\"}")" || status="000"
  if [[ "$status" == 200 ]]; then
    echo "Registered $TUNNEL_URL with the translate function."
  else
    echo "Registering the tunnel failed (HTTP $status): $(cat "$LOG_DIR/register.json" 2>/dev/null)"
    echo "Is LOCAL_LLM_TOKEN on Supabase the same as $TOKEN_FILE?"
    return 1
  fi
}

warm_up() {
  echo "Warm-up translation (loads the model into memory)…"
  sleep 1
  curl -sS --max-time 90 -X POST "$FUNCTION_URL" -H "Content-Type: application/json" \
    -d '{"text":"祂早就认识我们，这让我很安心。","source_lang":"zh-Hans","target_langs":["en"]}' || true
  echo
}

# 2. Proxy, 3. tunnel + register, 4. warm-up
start_proxy
start_tunnel || exit 1
warm_up

caffeinate -dims -w $$ &
echo
echo "Translation backend is up. Keep this window open (and the Mac online) during the demo."
echo "Logs: $LOG_DIR"

# Watchdog: restart whatever dies, and re-register a new tunnel URL.
# A quick tunnel can also stay running after Cloudflare drops it ("Tunnel not found"), so every
# 30 s the public URL is checked too; after 3 failed checks in a row the tunnel is replaced.
TICK=0 TUNNEL_FAILS=0
while true; do
  sleep 5
  TICK=$((TICK + 1))
  if ! kill -0 "$PROXY_PID" 2>/dev/null; then echo "Proxy exited — restarting."; start_proxy; fi
  if ! kill -0 "$TUNNEL_PID" 2>/dev/null; then
    echo "Tunnel exited — restarting."
    TUNNEL_FAILS=0
    start_tunnel || echo "Tunnel restart failed; retrying in 5s."
  elif (( TICK % 6 == 0 )); then
    if curl -fsS -o /dev/null --max-time 8 --doh-url https://1.1.1.1/dns-query "$TUNNEL_URL/health" 2>/dev/null; then
      TUNNEL_FAILS=0
    else
      TUNNEL_FAILS=$((TUNNEL_FAILS + 1))
      if (( TUNNEL_FAILS >= 3 )); then
        echo "Tunnel stopped answering — replacing it."
        kill "$TUNNEL_PID" 2>/dev/null || true
        wait "$TUNNEL_PID" 2>/dev/null || true
        TUNNEL_FAILS=0
        start_tunnel || echo "Tunnel restart failed; retrying in 5s."
      fi
    fi
  fi
done
