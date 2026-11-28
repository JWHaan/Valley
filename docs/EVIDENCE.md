# Evidence pack: Valley

This page holds what we measured, the conditions behind each number, what is simulated, and the limits. It is written for judges and teammates. The hypotheses and method are in [EXPERIMENT.md](EXPERIMENT.md).

**Status at the time of writing: nothing below has been measured yet.** Every result is a placeholder of the form `[[RESULT: … · N · device · network · date]]`. Task T1 fills each one from `Documents/probes-*.json` (phone) or `scripts/experiments/out/*.csv` (laptop), and pastes the raw output into the [appendix](#appendix-raw-probe-output).

**Before the pitch:** the person who ran the probes replaces every placeholder still unfilled with **"not measured"**. This is the last step of task T1. A placeholder never goes on a slide.

## Reporting rule

- Every number gives its N, device, network and date. For example: "P3 median `<m>` ms, p90 `<p>` ms (N = `<n>`, `<device>` `<OS>`, `<network>`, `<date>`)".
- Failures and timeouts are counted and reported, never rounded away. "None observed in N" is not "never".
- Separate what was measured, what was observed once, and what is expected from the code but not run.
- Laptop numbers describe the server path only, and are never presented as the phone experience.
- No keys, project URLs or tunnel hosts appear in this pack. The tunnel is always written `https://<tunnel>.trycloudflare.com`.

---

## Results by probe

| Probe | What it measures | Planned N | Conditions | Result | What it does not show |
|---|---|---|---|---|---|
| P1 Coverage (H1) | permitted versions per language tag (`en`, `zh`, `ms`, `ta`, `zh-Hans`, no tag), whether Valley's chosen version is permitted, `hasNativeVersion` | one list call per tag | `[[RESULT: P1 device · OS · network · date]]` | `[[RESULT: P1 counts per tag · chosen version permitted y/n · working zh tag]]` | anything about quality or reading behaviour |
| P2 Verse alignment (H2) | verse count of every plan chapter in BSB, CSBS and IRVTam | every plan chapter | `[[RESULT: P2 device · network · date]]` | `[[RESULT: P2 chapters checked · mismatches listed · failures]]` | whether the translations agree in meaning |
| P3 Licensed verse latency (H3) | CSBS (简体中文) verse text from tap to text, cold chapter cache | 30 | `[[RESULT: P3 device · OS · network · date]]` | `[[RESULT: P3 median ms / p90 ms / max ms · first-in-chapter vs reused · failures · N=30]]` | other versions, or other networks |
| P4 Study aid en → ms (H4) | translate on 20 BSB verse texts inside a 10 s deadline | 20 | `[[RESULT: P4 device · OS · network · date]]` | `[[RESULT: P4 median ms / p90 ms / max ms · nil · empty · missing ms · timeouts · N=20]]` | study-aid quality, which nobody has rated |
| P4b Translate zh → en (H5) | translate on up to 10 Chinese group comments | ≤ 10 (actual N recorded) | `[[RESULT: P4b device · network · date]]` | `[[RESULT: P4b median ms / p90 ms · failures · actual N]]` | translation quality |
| Deadline drill (H4) | one real translate call with a 0.5 s deadline. A pass is nil, which proves "failed + Try again" is reachable. | 1 | `[[RESULT: drill device · network · date]]` | `[[RESULT: deadline drill PASS/FAIL]]` | real-world timeout frequency |
| Cancel drill (H4) | a 10 s translate cancelled after 0.2 s. A pass is nil in under 1 s. | 1 | `[[RESULT: drill device · network · date]]` | `[[RESULT: cancel drill PASS/FAIL · ms]]` | anything beyond cancellation |
| Laptop translate probe | `probe_translate.sh -n 20`, en → ms, `curl --max-time 15` | 20 | `[[RESULT: laptop machine · macOS · NETWORK_LABEL · date]]` | `[[RESULT: laptop median ms / p90 ms / max ms · failures · timeouts · first call ms · N=20]]` | the phone experience (server path only) |

### Two-phone reflections (H5)

Filmed on both phones, with times read from the video. "Appears" is the time from tap on the sending phone to the reflection appearing on the receiver. "Translated" is the time from tap to the translation landing.

| Direction | Post | Appears (s) | Translated (s) | Appeared before translation? |
|---|---|---|---|---|
| en → zh-Hans | 1–5 | `[[RESULT: H5 en→zh appears · N=5]]` | `[[RESULT: H5 en→zh translated · N=5]]` | `[[RESULT: count of 5]]` |
| zh-Hans → en | 1–5 | `[[RESULT: H5 zh→en appears · N=5]]` | `[[RESULT: H5 zh→en translated · N=5]]` | `[[RESULT: count of 5]]` |

Conditions: `[[RESULT: H5 phones · OS · network · date]]`

### People at the venue (H6)

| Task | Successes / actual N | Notes |
|---|---|---|
| (a) a one-language reader finds Copy without extra options | `[FEEDBACK SESSION n: pending]` | |
| (b) a bilingual reader opens the verse in their second language within 10 s, unaided | `[FEEDBACK SESSION n: pending]` | |
| (c) after the study aid, answers "Is this text Scripture?" correctly | `[FEEDBACK SESSION n: pending]` | |
| (d) posts a reflection on a verse | `[FEEDBACK SESSION n: pending]` | |

Target N = 5. Record the actual N, even if it is 0.

### Clean for one-language readers (H7)

| Screen (Sarah, illustrative persona) | Affordances counted |
|---|---|
| Home | `[[RESULT: H7 Home]]` |
| Bible | `[[RESULT: H7 Bible]]` |
| Plans | `[[RESULT: H7 Plans]]` |
| Discover | `[[RESULT: H7 Discover]]` |
| You | `[[RESULT: H7 You]]` |
| Verse sheet | `[[RESULT: H7 verse sheet]]` |
| **Total** | `[[RESULT: H7 total · counted by (role, not the screen's author) · date]]` |

The counting rule is in [EXPERIMENT.md](EXPERIMENT.md#h7).

<a id="device-checks"></a>
### Device checks (integration, iPhone 15, iOS 27.2.1)

These come from the integration package. Record each pass or fail here as well as in the PR.

| # | Check | Result |
|---|---|---|
| 1 | A verse tap opens the sheet from the Bible tab, the plan passage card and the plan reader | `[DEVICE CHECK 1: pending]` |
| 2 | At 210 pt, tapping another verse updates "Selected:"; the colour row and the full tile row show; Translate → drag down → tap the next verse shows its action row | `[DEVICE CHECK 2: pending]` |
| 3 | `focusReference` dimming clears after the sheet closes, or stays in an acceptable way | `[DEVICE CHECK 3: pending]` |
| 4 | The `translate` SF Symbol renders | `[DEVICE CHECK 4: pending]` |
| 5 | The group loads on Home at cold launch without opening Plans; pushed views show their navigation bar | `[DEVICE CHECK 5: pending]` |
| 6 | A shake with the sheet open closes it, then shows the persona sheet; the pill mode does not carry over | `[DEVICE CHECK 6: pending]` |
| 7 | Ah Ma: every Valley-owned label is zh-Hans; note which SDK chrome stays English | `[DEVICE CHECK 7: pending]` |
| 8 | Two-device realtime: a post on phone A appears on phone B, and the translation arrives by UPDATE | `[DEVICE CHECK 8: pending]` |
| 9 | Home → Today → Bible → verse → Reflect shows the prefilled composer | `[DEVICE CHECK 9: pending]` |
| 10 | Today and Community show the same day number | `[DEVICE CHECK 10: pending]` |
| 11 | Sarah: screenshots of all five tabs and the verse sheet (H7) | `[DEVICE CHECK 11: pending]` |
| 12 | Highlight paint persists across tab changes and a persona switch, per member | `[DEVICE CHECK 12: pending]` |
| 13 | Listen plays in en, zh-Hans and ms (BSB), with "Device voice · not a recorded Bible"; Tamil plays or shows "no voice"; it stops on a persona switch and on sheet close | `[DEVICE CHECK 13: pending]` |
| 14 | A verse image shares with licensed text, label · ABBR, copyright and attribution; a search for "love" opens the Bible at a verse | `[DEVICE CHECK 14: pending]` |
| 15 | A shared prayer appears on the other phone, then arrives translated; a private prayer never appears there | `[DEVICE CHECK 15: pending]` |
| 16 | Before the library migration every library action shows "Saved on this phone only" with no crash; after it, a save syncs across phones | `[DEVICE CHECK 16: pending]` |

---

## Facts about the build (from the code, not measurements)

- **SDK:** YouVersion platform-sdk-swift 5.7.0.
- **Versions chosen in code:** BSB (English, also the Malay fallback), CSBS (简体中文) and IRVTam (Tamil). P1 confirms whether they are permitted. An earlier code comment gives a permitted-version count and says that none exist for Malay. It is not cited here until P1 re-measures it.
- **Deadlines (design constants):** "Still working…" at 4 s, failed + Try again at 10 s total, through `withDeadline`. These are thresholds the app enforces, not measured speeds.
- **Translation pipeline:** app → the `translate` Edge Function → a token-checking proxy and tunnel (`https://<tunnel>.trycloudflare.com`) → an open-weights model (Gemma 4 via Ollama) on a team laptop. The function returns the model name. `[[RESULT: model name returned · date]]`
- **Optional hosted fallback:** the Edge Function can fall back to a hosted OpenAI-compatible API if one is configured. If it is, reflection text leaves our machines. `[[RESULT: hosted fallback configured on demo day? yes/no]]`
- **Insert-first:** `GroupStore.sendsBeforeTranslating = true`. Translations are patched on afterwards by realtime UPDATE, and missing ones are retried for about four minutes.
- **Library:** optimistic writes. The sync state is live, phone-only or offline. The phone cache lives under Application Support, one file per member.

<a id="what-is-simulated"></a>
## What is simulated

- **Group membership is seeded.** Sarah, Wei and Ah Ma are illustrative personas, in one seeded group.
- **Database access is an open demo policy.** Supabase row level security allows any client with the public key to read and write.
- **Translations come from a laptop-hosted model,** reached over a tunnel through the `translate` Edge Function. One laptop is a single point of failure.
- **The Edge prompt is written for reflections, not Scripture.**
- **Reflections that quote Scripture are machine-translated like any other text.** The prompt does not stop this.
- **Plan prose that quotes Scripture is the plan writer's rendering,** labelled as such, not a licensed Bible.
- **The Malay and Tamil strings are machine-drafted and unreviewed.** This covers UI strings and plan text.
- **There is no licensed Malay Bible** through our key. Malay readers get BSB in English, with a notice.
- **The personal-library tables use the same open demo policy.** Any anonymous client can read and write highlights, bookmarks, notes and prayers.
- **Listen uses the iPhone's built-in voice.** It is not a recorded audio Bible.
- **The streak and badges count only real activity on this phone's calendar.** Nothing is seeded.
- **Until the library migration runs, the library is on the phone only.** That covers highlights, saves, notes and prayers. `[[RESULT: library migration run on the live project? yes/no · date]]`

<a id="limits"></a>
## Limits

- **Translation**
  - One laptop and one tunnel carry all translation, so latency depends on them and on the venue network.
  - Translation quality is not rated in any direction, because no native reviewer has checked the outputs.
  - The study aid's verse quality is unknown, because the prompt targets reflections.
- **Coverage**
  - There are four languages, and each person has at most two.
  - There is no licensed Malay Scripture through this key.
- **Content**
  - The plan content is the team's own, and has not been reviewed by native readers in Chinese, Malay or Tamil.
  - The paraphrase label relies on curly quotation marks. A quote without them is not labelled, and a quote of a person gets the same cautious label.
- **Security**
  - The database rules are open, there is no sign-in, and a member is chosen by the demo persona switcher.
  - If the hosted fallback is configured, reflection text goes to a third party.
- **Offline**
  - Offline use is on one phone only, with no translation.
- **Platform**
  - Highlight paint without sign-in relies on SDK behaviour read from its source, not documented. The SDK also clears its cache when the signed-in account changes.
  - SDK reader chrome may stay English on a zh-Hans phone (device check 7).
  - The phone may have no Tamil or Chinese voice installed for Listen.
- **Testing**
  - There are no automated tests.
  - N is small for every probe.
  - Nothing here is from a week of real use, more than three members, or concurrent posting.

<a id="validate-next"></a>
## Validate next

The same twelve questions as [EXPERIMENT.md](EXPERIMENT.md#validate-next). Only real users can answer them.

1. Do multilingual readers recognise the split "I read in" and "I pray in", or do they describe their languages some other way (by setting, by person, by mood)?
2. Is two languages enough? How many people in this region would name three or more, including languages or dialects with no written Bible in the app?
3. When a verse is shown in the heart language, do people want a glance (a sheet) or to keep reading in that language from there on?
4. Does an older Mandarin-only reader manage onboarding, the daily reading and posting a reflection unaided? Where does she stop?
5. Do group members trust a machine-translated reflection from someone they love? How often do they open the original? Does a visible "translated" label help or distance?
6. How do people feel about their own reflection being machine-translated for others? Do they want to see or approve what was sent in their name?
7. Does the bilingual member feel relieved of interpreting, or does she now check the machine's work instead?
8. What rhythm do mixed-language cell groups actually keep: daily, weekly before meeting, or only in the meeting? Does a visible "who has read" help or pressure?
9. For Malay-speaking Christians in Singapore and Malaysia, which terms for God and which Bible versions are acceptable, and who should decide for a group?
10. Is a labelled machine study aid for a verse acceptable at all where no licensed version exists, to readers, pastors and Bible publishers? This one is for YouVersion and rights holders as much as for users.
11. Do one-language members notice any difference at all? (The goal is that they do not.)
12. Would groups use this inside the Bible app they already have, or does it need to be there to be used at all?

## Next experiment

- Native-speaker review of the Malay and Tamil strings and of study-aid output quality.
- A week-long group with real families.
- A licensed Malay version, if one becomes available.

<a id="venue-feedback-log"></a>
## Venue feedback log

Entries come only from real people at the venue, given with consent, quoted verbatim and dated. Record the role only, never a name. The log starts empty.

| Date | Who (role only) | Task | What they did | Verbatim quote | Consent y/n |
|---|---|---|---|---|---|

## Pre-pitch checklist (end of task T1)

- [ ] The raw probe output is pasted into the appendix below.
- [ ] Every `[[RESULT: …]]` placeholder is filled from that output, with N, device, network and date.
- [ ] Every `[DEVICE CHECK n: pending]` and `[FEEDBACK SESSION n: pending]` is filled.
- [ ] Every placeholder still unfilled is replaced with "not measured".
- [ ] No key, project URL or tunnel host appears anywhere in `docs/` or the README.

---

<a id="appendix-raw-probe-output"></a>
## Appendix: Raw probe output

For task T1 to paste into. Leave it empty until the probes have run. Paste the output as it came, without editing. The probe files contain no keys, URLs, Scripture text or comment text.

### Phone: `Documents/probes-<yyyyMMdd-HHmm>.json`

```
```

### Laptop: `scripts/experiments/out/translate-<UTC>.csv` and the printed summary

```
```
