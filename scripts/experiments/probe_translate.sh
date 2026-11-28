#!/usr/bin/env bash
# probe_translate.sh: latency probe for the translate Edge Function, run from a laptop.
#
# Sends N POSTs with the same body shape the app sends (TranslationService -> SupabaseGroupBackend
# -> functions.invoke("translate")): {"text", "source_lang", "target_langs": [..]}, with the same
# two headers supabase-swift adds (Authorization: Bearer <anon key>, apikey: <anon key>).
#
# Prints N, median, p90, max, failures, timeouts, the date, this machine and NETWORK_LABEL, and
# writes one CSV row per call to scripts/experiments/out/ (git-ignored). It never prints the URL or
# the key, and never stores request or response text.
#
# Usage:
#   SUPABASE_URL=... SUPABASE_ANON_KEY=... NETWORK_LABEL="home Wi-Fi" \
#     scripts/experiments/probe_translate.sh [-n 20] [-s en] [-t ms] [-f inputs.txt]
#
#   -n N     number of calls (default 20)
#   -s LANG  source_lang (default en)
#   -t LANG  target language, repeat for several (default ms)
#   -f FILE  input texts, one per line (default: built-in neutral test sentences)
#   -h       this help
set -euo pipefail

usage() {
  sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

die() {
  printf 'probe_translate: %s\n' "$1" >&2
  exit "${2:-1}"
}

N=20
SOURCE_LANG="en"
TARGETS=()
INPUT_FILE=""

while getopts ":n:s:t:f:h" opt; do
  case "$opt" in
    n) N="$OPTARG" ;;
    s) SOURCE_LANG="$OPTARG" ;;
    t) TARGETS+=("$OPTARG") ;;
    f) INPUT_FILE="$OPTARG" ;;
    h) usage; exit 0 ;;
    :) die "option -$OPTARG needs a value (see -h)" 2 ;;
    *) die "unknown option -$OPTARG (see -h)" 2 ;;
  esac
done
if [ "${#TARGETS[@]}" -eq 0 ]; then TARGETS=("ms"); fi

case "$N" in
  ''|*[!0-9]*) die "-n must be a positive whole number" 2 ;;
esac
[ "$N" -ge 1 ] || die "-n must be at least 1" 2

valid_lang() {
  case "$1" in
    en|zh-Hans|ms|ta) return 0 ;;
    *) return 1 ;;
  esac
}
valid_lang "$SOURCE_LANG" || die "-s must be one of: en zh-Hans ms ta" 2
for t in "${TARGETS[@]}"; do
  valid_lang "$t" || die "-t must be one of: en zh-Hans ms ta" 2
  [ "$t" != "$SOURCE_LANG" ] || die "-t must differ from -s (the function skips the source language)" 2
done

# --- Environment (never echoed) ---------------------------------------------------------------
if [ -z "${SUPABASE_URL:-}" ]; then die "SUPABASE_URL is not set"; fi
if [ -z "${SUPABASE_ANON_KEY:-}" ]; then die "SUPABASE_ANON_KEY is not set"; fi
if [ -z "${NETWORK_LABEL:-}" ]; then
  die "NETWORK_LABEL is not set. Name the network (e.g. NETWORK_LABEL=\"venue Wi-Fi\"); every number must state it."
fi
case "$SUPABASE_URL" in
  https://*) ;;
  *) die "SUPABASE_URL must start with https://" ;;
esac
case "$SUPABASE_ANON_KEY" in
  *[[:space:]]*) die "SUPABASE_ANON_KEY contains whitespace" ;;
esac
command -v curl >/dev/null 2>&1 || die "curl is required"
command -v awk >/dev/null 2>&1 || die "awk is required"

ENDPOINT="${SUPABASE_URL%/}/functions/v1/translate"

# --- Inputs -------------------------------------------------------------------------------------
INPUTS=()
if [ -n "$INPUT_FILE" ]; then
  [ -r "$INPUT_FILE" ] || die "cannot read -f file"
  while IFS= read -r line || [ -n "$line" ]; do
    trimmed="$(printf '%s' "$line" | awk '{$1=$1; print}')"
    if [ -n "$trimmed" ]; then INPUTS+=("$line"); fi
  done < "$INPUT_FILE"
  [ "${#INPUTS[@]}" -gt 0 ] || die "-f file has no non-empty lines"
else
  # Neutral probe inputs (not Scripture, not real user posts), written in the source language's
  # register of a short group reflection. English only; use -f for other source languages.
  [ "$SOURCE_LANG" = "en" ] || die "built-in inputs are English; pass -f with $SOURCE_LANG text"
  INPUTS=(
    "We read the passage together tonight and talked about it afterwards."
    "This verse reminded me that I am not alone this week."
    "I want to remember this when work gets busy."
    "Our group met at the cafe and prayed for each other."
    "I found the second half of the chapter hard to understand."
    "Thank you for sharing your story, it encouraged me."
    "I read this on the train before my exam."
    "My grandmother used to say these words to me."
    "Can someone explain what the writer meant here?"
    "I will try to read again tomorrow morning."
  )
fi

json_escape() {
  # Escapes backslash, double quote and control characters for a JSON string value.
  printf '%s' "$1" | awk '
    BEGIN { ORS = "" }
    {
      if (NR > 1) printf "\\n"
      s = $0
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      gsub(/\t/, "\\t", s)
      gsub(/\r/, "\\r", s)
      gsub(/\f/, "\\f", s)
      gsub(/\010/, "\\b", s)
      print s
    }'
}

TARGETS_JSON=""
for t in "${TARGETS[@]}"; do
  if [ -n "$TARGETS_JSON" ]; then TARGETS_JSON="$TARGETS_JSON,"; fi
  TARGETS_JSON="$TARGETS_JSON\"$t\""
done

# --- Output files -------------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="$SCRIPT_DIR/out"
mkdir -p "$OUT_DIR"
if [ ! -f "$OUT_DIR/.gitignore" ]; then
  printf '*\n!.gitignore\n' > "$OUT_DIR/.gitignore"
fi
STAMP="$(date -u +%Y%m%d-%H%M%S)"
CSV="$OUT_DIR/translate-$STAMP.csv"

csv_field() {
  # Quotes a CSV field and doubles embedded quotes.
  printf '"%s"' "$(printf '%s' "$1" | sed 's/"/""/g')"
}

printf 'run_index,started_at_utc,source_lang,target_langs,http_code,curl_exit,time_ms,outcome,network_label\n' > "$CSV"

# Headers go through a private temp file so the key never appears in the process list.
umask 077
HEADER_FILE="$(mktemp "${TMPDIR:-/tmp}/probe_translate.XXXXXX")"
SAMPLES_FILE="$(mktemp "${TMPDIR:-/tmp}/probe_translate_ms.XXXXXX")"
cleanup() { rm -f "$HEADER_FILE" "$SAMPLES_FILE"; }
trap cleanup EXIT INT TERM
{
  printf 'Authorization: Bearer %s\n' "$SUPABASE_ANON_KEY"
  printf 'apikey: %s\n' "$SUPABASE_ANON_KEY"
  printf 'Content-Type: application/json\n'
} > "$HEADER_FILE"

# --- Run ----------------------------------------------------------------------------------------
RUN_DATE="$(date '+%Y-%m-%d %H:%M %Z')"
MACHINE="$(uname -m)"
if command -v sw_vers >/dev/null 2>&1; then
  OS_LABEL="macOS $(sw_vers -productVersion)"
else
  OS_LABEL="$(uname -sr)"
fi
TARGET_LABEL="$(IFS=' '; printf '%s' "${TARGETS[*]}")"

printf 'Translate probe: %s -> %s, N = %d, network "%s"\n' "$SOURCE_LANG" "$TARGET_LABEL" "$N" "$NETWORK_LABEL"

FAILURES=0
TIMEOUTS=0
FIRST_MS=""
i=0
while [ "$i" -lt "$N" ]; do
  text="${INPUTS[$((i % ${#INPUTS[@]}))]}"
  body="{\"text\":\"$(json_escape "$text")\",\"source_lang\":\"$SOURCE_LANG\",\"target_langs\":[$TARGETS_JSON]}"
  started="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  rc=0
  result="$(printf '%s' "$body" | curl -s -o /dev/null -w '%{time_total} %{http_code}' --max-time 15 \
    -X POST -H @"$HEADER_FILE" --data-binary @- "$ENDPOINT")" || rc=$?

  time_s="${result%% *}"
  code="${result##* }"
  [ -n "$time_s" ] || time_s="0"
  [ -n "$code" ] || code="000"
  ms="$(awk -v t="$time_s" 'BEGIN { printf "%d", t * 1000 + 0.5 }')"

  if [ "$rc" -eq 28 ]; then
    outcome="timeout"
    TIMEOUTS=$((TIMEOUTS + 1))
  elif [ "$rc" -ne 0 ]; then
    outcome="network_error"
    FAILURES=$((FAILURES + 1))
  elif [ "$code" != "200" ]; then
    outcome="http_error"
    FAILURES=$((FAILURES + 1))
  else
    outcome="ok"
    printf '%s\n' "$ms" >> "$SAMPLES_FILE"
    if [ -z "$FIRST_MS" ]; then FIRST_MS="$ms"; fi
  fi

  printf '%d,%s,%s,%s,%s,%d,%d,%s,%s\n' "$((i + 1))" "$started" "$SOURCE_LANG" \
    "$(csv_field "$TARGET_LABEL")" "$code" "$rc" "$ms" "$outcome" "$(csv_field "$NETWORK_LABEL")" >> "$CSV"
  printf '  %2d/%d  %-13s %6d ms  (HTTP %s)\n' "$((i + 1))" "$N" "$outcome" "$ms" "$code"
  i=$((i + 1))
done

# --- Summary ------------------------------------------------------------------------------------
OK_COUNT="$(awk 'END { print NR }' "$SAMPLES_FILE")"
if [ "$OK_COUNT" -gt 0 ]; then
  STATS="$(sort -n "$SAMPLES_FILE" | awk '
    { v[NR] = $1 }
    END {
      n = NR
      if (n % 2 == 1) { median = v[(n + 1) / 2] } else { median = int((v[n / 2] + v[n / 2 + 1]) / 2 + 0.5) }
      rank = int(0.9 * n); if (rank < 0.9 * n) rank++; if (rank < 1) rank = 1
      printf "%d %d %d", median, v[rank], v[n]
    }')"
  MEDIAN="${STATS%% *}"
  rest="${STATS#* }"
  P90="${rest%% *}"
  MAX="${rest##* }"
else
  MEDIAN="n/a"; P90="n/a"; MAX="n/a"
fi

printf '\n'
printf 'Date:      %s\n' "$RUN_DATE"
printf 'Machine:   %s, %s (laptop, not the phone)\n' "$MACHINE" "$OS_LABEL"
printf 'Network:   %s\n' "$NETWORK_LABEL"
printf 'Direction: %s -> %s\n' "$SOURCE_LANG" "$TARGET_LABEL"
printf 'N:         %d (successful: %d)\n' "$N" "$OK_COUNT"
printf 'Median:    %s ms\n' "$MEDIAN"
printf 'p90:       %s ms\n' "$P90"
printf 'Max:       %s ms\n' "$MAX"
printf 'Failures:  %d\n' "$FAILURES"
printf 'Timeouts:  %d (curl --max-time 15)\n' "$TIMEOUTS"
if [ -n "$FIRST_MS" ]; then
  printf 'Note:      the first successful call (%s ms) may include a cold start; it is in the stats.\n' "$FIRST_MS"
fi
printf 'Stats are over successful calls only (HTTP 200). CSV: %s\n' "${CSV#"$SCRIPT_DIR"/}"
