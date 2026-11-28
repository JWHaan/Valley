# Experiments

Two probes produce the numbers behind Valley's evidence claims: one on the phone, one on a laptop.

**The reporting rule:** every number you quote must give its N, device, network and date, e.g.
"P3 median <m> ms, p90 <p> ms (N = <n>, <device> <OS>, <network>, <date>)". Until a
probe has actually run, write `[MEASURE: P3 median on venue Wi-Fi]` instead of a number. Never
round a failure away. Failures and timeouts are part of the result.

## 1. On the phone: ProbeView (DEBUG builds only)

Open the hidden demo sheet (triple-tap the version row in Settings, or shake the device), then go
to **SDK samples > Probes**. The screen and its link are compiled only in DEBUG builds.

1. Type the network in **Network**, e.g. `venue Wi-Fi` or `iPhone hotspot, 4G`. The Run buttons
   stay disabled until you do.
2. Leave **P3 cold start** on to time verses with an empty chapter cache.
3. Tap **Run** on one probe, or **Run all**. **Cancel** stops the run, and a cancelled probe saves
   nothing.
4. Each finished probe is appended to `Documents/probes-<yyyyMMdd-HHmm>.json`, one file per app
   launch. Tap **Export results** to AirDrop or save it.

Each result records `probe`, `n`, `device`, `osVersion`, `network`, `startedAt`, `finishedAt`,
`samplesMs`, `failures`, `timeouts`, `notes`, plus `medianMs`, `p90Ms` and `maxMs` computed over
successful samples. `n` = successes + failures + timeouts. Results never contain keys, URLs,
Scripture text, comment text or translated text.

| Probe | What it measures | Counts as a sample |
|---|---|---|
| P1 Coverage | For each language tag Valley uses (`en`, `zh`, `ms`, `ta`, plus the alternative `zh-Hans` and no tag), how many versions this app key may read, whether Valley's chosen version is among them, and `hasNativeVersion`. The notes say which Chinese tag returned versions, which settles `AppLang.apiLanguageTag`. | each successful list call |
| P2 Verse alignment | The verse count of every chapter in both plans (main passages and "also read") in each licensed version Valley uses (BSB, CSBS, IRVTam). Lists chapters whose counts differ, and passages that ask for a verse a version lacks. | each successful count call |
| P3 Licensed verse latency | `VerseText.plain` in CSBS (zh-Hans) for 30 distinct plan verses, round-robin across chapters, from tap to text. The notes separate the first verse of each chapter (a chapter fetch) from the verses that reuse it. Refs already timed this launch are skipped, because VerseText caches text per launch, so relaunch to rerun at full N. | `.text` outcomes |
| P4 Study aid en → ms | `TranslationService.translate` on 20 distinct BSB verse texts, en → ms, each inside `withDeadline(10 s)`. Counts nil (call failed), `[:]` (empty / local backend), a reply missing the `ms` key, and timeouts separately. It does not judge quality. | translated replies |
| P4b Translate zh → en | The same on up to 10 distinct Chinese group comments from `GroupStore.comments`. Records the real N, which may be under 10. | translated replies |
| Deadline drill | One real translate call with a 0.5 s deadline. PASS = it returned nil, which proves the failed + Try again state is reachable. | n/a (a timeout is the pass) |
| Cancel drill | A 10 s `withDeadline` translate inside a Task, cancelled after 0.2 s. PASS = nil in under 1 s. | total time to return |

With the local demo backend (no live group backend configured) translate returns `[:]` at once, so
P4 and P4b report failures and the two drills report "not proven". The setup card shows which
backend is active. Run the translate probes against the live backend.

## 2. On a laptop: probe_translate.sh

Times the translate Edge Function from a laptop, with the same request body and headers the app
sends. Use it to separate server latency from phone and SDK overhead.

```sh
export SUPABASE_URL=...          # project URL, from the dashboard (never commit it)
export SUPABASE_ANON_KEY=...     # the publishable / anon key, never a secret key
export NETWORK_LABEL="home Wi-Fi"
scripts/experiments/probe_translate.sh            # 20 calls, en -> ms
scripts/experiments/probe_translate.sh -n 50 -t ms -t zh-Hans
scripts/experiments/probe_translate.sh -s zh-Hans -t en -f my_zh_lines.txt
```

- The script exits if `SUPABASE_URL`, `SUPABASE_ANON_KEY` or `NETWORK_LABEL` is unset. It never
  prints the URL or the key: the key is passed to curl through a private temp file, not the command
  line.
- Each call is `curl --max-time 15`. A call counts as a success only on HTTP 200 (the function
  answers 4xx/5xx on any error), as a timeout on curl exit 28, and as a failure otherwise.
- Built-in inputs are short neutral English sentences, not Scripture and not real user posts. Use
  `-f` for other source languages (one text per line).
- It prints N, median, p90, max, failures, timeouts, the date, the laptop (`uname -m`, macOS
  version) and the network label. The first call may include a cold start, and the output says
  which call that was.
- One CSV per run goes to `scripts/experiments/out/translate-<UTC stamp>.csv`. Columns: run index,
  start time, languages, HTTP code, curl exit, ms, outcome, network label. No text is stored. `out/`
  is git-ignored.

Laptop numbers describe the server path only. Quote them as laptop numbers, never as the phone
experience.
