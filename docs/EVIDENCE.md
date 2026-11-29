# Evidence pack: Valley

This page holds what we measured, the conditions behind each number, what is simulated, and the limits. It is written for judges and teammates. The hypotheses and method are in [EXPERIMENT.md](EXPERIMENT.md).

**Status, 29 Nov 2026, about 07:40 SGT.** Task T1 has run once, as an overnight rehearsal and not at the venue.

- **Phone probes** ran on the demo iPhone 15 on 5G cellular, 07:25:59–07:26:56 SGT.
- **The laptop probe** ran on home Wi-Fi at 07:29 SGT.

The numbers below come from that run. The raw output is pasted unedited in the [appendix](#appendix-raw-probe-output). Anything with no real number says **"not measured"**.

**Before the pitch:** re-run T1 on the venue network (the prep list in [PITCH.md](PITCH.md)). The venue run replaces the rehearsal numbers. If it cannot be re-run, quote these as "overnight rehearsal, 5G, 29 Nov", never as venue numbers.

## Reporting rule

- Every number gives its N, device, network and date. For example: "P3 median 575 ms, p90 696 ms (N = 30, iPhone 15 iOS 27.2.1, 5G, 29 Nov 2026)".
- Failures and timeouts are counted and reported, never rounded away. "None observed in N" is not "never".
- We keep three kinds apart: what was measured, what was observed once, and what is expected from the code but was not run.
- Laptop numbers describe the server path only. They are never presented as the phone experience.
- No keys, project URLs or tunnel hosts appear in this pack. The tunnel is always written `https://<tunnel>.trycloudflare.com`.

---

## Results by probe

**Phone run conditions (P1–P4b and both drills)**

| | |
|---|---|
| Device | iPhone 15 (iPhone15,4), iOS 27.2.1 |
| Network | 5G cellular |
| When | 29 Nov 2026, 07:25:59–07:26:56 SGT |
| How | ProbeView "Run all", as Wei (illustrative persona), on the overnight fix build (`32645a2` plus `4ef9f81`, `d297709` and `3618954`) |

Translate calls went from the app to the `translate` Edge Function, then through `https://<tunnel>.trycloudflare.com` to the laptop model. The laptop was on home Wi-Fi.

| Probe | What it measures | N | Result | What it does not show |
|---|---|---|---|---|
| P1 Coverage (H1) | Permitted versions per language tag | 6 list calls, 2 failed | See the breakdown below this table. The successful calls took 1–6 ms, so the SDK probably answered from its cache. | Whether any permitted version is Malay. The `ms` call failed rather than returning an empty list. The no-tag call returned 276 language tags, but the probe printed only the first 12 (none of them `ms`), so the rest were not checked. Nothing about quality. |
| P2 Verse alignment (H2) | Verse count of every plan chapter in BSB, CSBS and IRVTam | 117 (39 chapters × 3 versions), 0 failures | All 39 chapters returned a count in every version. There were 3 mismatches, listed below this table. 0 passages ran past a version's last verse. | Whether the versions agree in meaning. Whether a plan passage touches the extra verses. |
| P3 Licensed verse latency (H3) | CSBS (简体中文) verse text, with the SDK chapter cache cleared first. All 30 samples were the first verse loaded from their chapter. | 30, 0 failures, 0 timeouts | Median **575 ms**, p90 **696 ms**, max **1328 ms**. The first sample (ROM 8:28) took 6 ms, which is too fast for a network fetch, so that chapter was probably still in memory. We did not check why. | Other versions. The venue network. |
| P4 Study aid en → ms (H4) | Translate on 20 distinct BSB verse texts, each inside a 10 s deadline | 20: 0 failed, 0 empty, 0 missing `ms`, 0 timeouts | Median **1250 ms**, p90 **2041 ms**, max **3143 ms** (the first call). Every call ended within 10.5 s. | Quality. Nobody has rated the Malay output, and the prompt was written for reflections, not Scripture. |
| P4b Translate zh → en (H5) | Translate on the Chinese group comments on the phone | 4 (10 requested; only 4 distinct Chinese comments were loaded), 0 failures | Median **884 ms**, p90 = max **1181 ms**. Samples: 836, 931, 661 and 1181 ms. | Quality. N is 4, not 10. |
| Deadline drill (H4) | One real translate call with a 0.5 s deadline | 1 | **PASS**: nil after 507 ms, so "failed + Try again" is reachable. | How often real calls time out. |
| Cancel drill (H4) | A translate call cancelled at 0.2 s | 1 | **PASS**: nil 213 ms after the start. | Anything beyond cancellation. |
| Laptop translate probe | `probe_translate.sh -n 20`, en → ms, `curl --max-time 15`. Run on the laptop (arm64, macOS 27.2.1), home Wi-Fi through the quick tunnel, 29 Nov 2026 07:29 SGT. | 20: 20 HTTP 200, 0 failures, 0 timeouts | Median **837 ms**, p90 **975 ms**, max **1250 ms** (the first call). | The phone experience, because this is the server path only. The script's 10 sentences repeat, so calls 11–20 are the same as calls 1–10. The run sent a placeholder key, not the app key (see [Limits](#limits)). |

**P1 breakdown (H1)**

| Tag | Result |
|---|---|
| `en` | 11 permitted, including BSB (3034) |
| `zh` | 3 permitted, including CSBS (43). Tags returned: `zh`, `zh-Hant-TW`. |
| `zh-Hans` | The call failed (976 ms) |
| `ms` | The call failed (1072 ms) |
| `ta` | 1 permitted, IRVTam (1899) |
| no tag | 359 permitted |

The working Chinese tag is `zh`.

**P2 mismatches (H2)**

| Chapter | en | zh-Hans | ta |
|---|---|---|---|
| MAT 18 | 34 | 35 | 35 |
| JHN 5 | 46 | 47 | 47 |
| MRK 9 | 48 | 50 | 50 |

These are probably the verses BSB leaves out of the main text (Matthew 18:11, John 5:4, Mark 9:44 and 9:46). We did not check this verse by verse.

**Against the thresholds set in advance** ([EXPERIMENT.md](EXPERIMENT.md)):

| Hypothesis | Rehearsal result |
|---|---|
| H1 | Holds for en, zh and ta. For ms the result is "not shown": the call failed, which is different from finding none. |
| H2 | Every mismatch is listed. |
| H3 | Met on rehearsal 5G (575 ms median against a 1.5 s threshold; 696 ms p90 against 4 s). Not measured on the venue network. |
| H4 | Met on rehearsal 5G (1250 ms median against a 6 s threshold; all 20 calls ended by 10 s; both drills passed). Not measured on the venue network. |

### Overnight timings on the phone (driver timings, not probes)

These came from the XCUITest phone driver's step timings and screenshots during the overnight steps.

- **Device:** Evan's iPhone 15.
- **Why they are upper bounds:** the driver's wait has a floor of about 1 s.
- **N:** 1 unless stated.
- **Status:** these are observations, not a study.

| What | When (29 Nov, SGT) | Network | Result |
|---|---|---|---|
| 简体中文 pane: tap to CSBS text | 06:52–06:55 | 5G | within about 3.5 s |
| Compare: tap to ±2 interleaved Chinese | 06:52–06:55 | 5G | within about 3.4 s |
| Malay Translate pane: tap to machine text in the study-aid panel | 07:15:50 | 5G | within about 4.2 s (whether the verse was already cached was not controlled) |
| Relaunch to Home with the group's presence row | 07:17:20 | 5G | within about 3.7 s (N = 3) |
| Plan day already translated (cached), tap to translated text | 07:19–07:21 | 5G | about 1.7 s or less (3 taps) |
| First Tamil translation of the shared plan, from picking தமிழ் to Tamil on Day 1 | 04:42 | not recorded | about 35 s (cold cache, before `69e3397`) |
| The same day after a relaunch with `69e3397` | 04:46 | not recorded | about 1.2 s, with no translation request |
| First Malay translation of the same plan | about 04:45 | not recorded | present when checked after a 50 s wait. When it arrived was not resolved. |
| Wei's new post, seen translated as Ah Ma on the **same phone** | 07:12:43 → 07:13:20 | 5G | within about 31–36 s, including 12–15 s of persona switching. "翻译稍后送达" was never seen. This is **not** an H5 result. |

### Two-phone reflections (H5)

**Not measured.** The rehearsal had one phone, so the post-first, translate-after window could not be seen. The plan for this is ready below ([V6](#venue-plans)).

| Direction | Post | Appears (s) | Translated (s) | Appeared before translation? |
|---|---|---|---|---|
| en → zh-Hans | 1–5 | not measured | not measured | not measured |
| zh-Hans → en | 1–5 | not measured | not measured | not measured |

### People at the venue (H6)

**Not run. Actual N = 0.** The plan is below ([V1](#venue-plans)).

| Task | Successes / actual N | Notes |
|---|---|---|
| (a) a one-language reader finds Copy without extra options | not run | |
| (b) a bilingual reader opens the verse in their second language within 10 s, unaided | not run | |
| (c) after the study aid, answers "Is this text Scripture?" correctly | not run | |
| (d) posts a reflection on a verse | not run | |

### Clean for one-language readers (H7)

**Not counted.** Sarah's screenshots have not been taken or counted. The plan is below ([V5](#venue-plans)).

| Screen (Sarah, illustrative persona) | Affordances counted |
|---|---|
| Home, Bible, Plans, Discover, You, Verse sheet | not counted |
| **Total** | not counted |

The counting rule is in [EXPERIMENT.md](EXPERIMENT.md#h7).

<a id="device-checks"></a>
### Device checks (iPhone 15, iOS 27.2.1, one phone)

These were checked overnight on 29 Nov by the integrate step (06:28–06:41) and the rehearse step (06:50–07:28), using the phone driver and screenshots. "Not checked" means nobody looked.

| # | Check | Result |
|---|---|---|
| 1 | A verse tap opens the sheet from the Bible tab, the plan passage card and the plan reader | **Partly.** On the Bible tab, Ah Ma gets the full sheet. Wei gets the drawer first, then "All actions" opens the sheet. Plan card and plan reader: not checked. |
| 2 | At 210 pt, tapping another verse updates "Selected:"; Translate → drag down → next verse | not checked |
| 3 | `focusReference` dimming clears after the sheet closes | not checked |
| 4 | The `translate` SF Symbol renders | **Observed** on the Malay Translate tile (07:15) |
| 5 | The group loads on Home at cold launch without opening Plans; pushed views show their navigation bar | **Observed** for the first part: "1 read today" appeared after a relaunch (N = 3). Navigation bars: not checked. |
| 6 | A shake with the sheet open closes it, then shows the persona sheet | not checked |
| 7 | Ah Ma: every Valley-owned label is zh-Hans; note which SDK chrome stays English | **Observed, with exceptions.** Home, Community and the verse sheet are in Chinese. The SDK's "Search" button stays English. The send-failure banner shows the system error in English ("The network connection was lost."). |
| 8 | Two-device realtime: a post on phone A appears on phone B, then the translation arrives by UPDATE | not checked (needs two phones) |
| 9 | Home → Today → Bible → verse → Reflect shows the prefilled composer | **Partly.** From the Bible tab, Reflect opens Community with the chip "Reflecting on Romans 8:28". The Home → Today path: not checked. |
| 10 | Today and Community show the same day number | not checked |
| 11 | Sarah: screenshots of all five tabs and the verse sheet (H7) | not done |
| 12 | Highlight paint persists across tab changes and a persona switch | not checked |
| 13 | Listen plays and says "Device voice · not a recorded Bible" | not checked |
| 14 | A verse image shares with attribution; a search for "love" opens a verse | not checked |
| 15 | A shared prayer appears on the other phone, then arrives translated; a private prayer never appears there | **Partly, on one phone.** Ah Ma's Community showed Wei's shared prayer in Chinese with "译自 English · 查看原文". The private-prayer part: not checked. |
| 16 | Library actions without the migration, and sync after it | not checked (see the facts below) |

<a id="team-observations"></a>
## Team observations on device (not user research)

These are engineering findings from building and testing Valley on Evan's iPhone on 28–29 Nov.

- **Qualitative only.** They say what we saw, not how often. We give no rates.
- **Not user research.** No user was involved.

| What we saw | When | What we did | Still open |
|---|---|---|---|
| **Script drift.** The small model sometimes finishes a word in another script, for example the Tamil "நேசித்த다는ことを", which ends in Korean and then Japanese. | Tamil smoke tests, night of 28–29 Nov | `ContentTranslator` sends a drifted answer back to be finished, naming the stray letters' language, for up to 3 attempts. If no attempt comes back clean, the last answer is kept. | Latin letters are always allowed (for names and references), so English left in an answer is not caught. |
| **Traditional characters in Simplified Chinese**, for example "一樣去愛" | overnight | An ICU Hant→Hans transform runs on every zh-Hans answer. 藉 is kept, because Simplified church writing uses it. | — |
| **English glosses in brackets**, for example "神（God）的爱" | 04:05 | `withoutGlosses` drops a bracketed Latin word after Chinese or Tamil text when it repeats the source. Other brackets are left alone. | Some gloss forms still get through. |
| **"Juan" kept in the Chinese devotional** of the shared Spanish plan | 04:02 | The client name map (`c7f0a27`, PlanNames) and the prompt's Bible-figure rule now give 约翰. Seen on the phone. | Tamil (one screen showed ஜுவான்) and Malay are self-checked only. |
| **María rendered as "Mary" and "Maria"** on the English plan detail | 04:35 | Fixed by `c7f0a27`. "María" was then seen in both places. | — |
| **Two Tamil words for God in one paragraph.** One Tamil devotional screen used கடவுள் three times and forms of தேவன் twice. | 03:18 | Nothing yet. The prompt sets God terms for Chinese (神, 祂) and Malay (Tuhan), but none for Tamil. | Yes. A church's choice; see [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md#god-terms). |
| **The Tamil Finish Day button read "finish tomorrow"** (நாளை முடி) | 04:06 | Changed to இன்றைய வாசிப்பை முடி. Seen on the phone at 04:07. | Still machine-drafted, and needs native review. |
| **The quick tunnel stopped answering** | night of 28 Nov | `40e6a0a` makes `start.sh` replace a tunnel that stops answering. | One laptop and one tunnel are still a single point of failure. |
| **Structured output returned 501.** Ollama's Apple Silicon (nvfp4) builds of Gemma 4 answer 501 "structured output is unavailable" to a `format` field. | night of 28 Nov | The function asks for JSON in the prompt and parses the reply (`translate/index.ts`). | — |
| **A fresh plan-day translation is slow:** about 35 s for Tamil, and Malay was present when checked after 50 s (N = 1 each, see the timings above). Cached days open in under about 2 s. | 04:42–04:46 | `69e3397` keeps translations (newest 2000) and the reading choice across relaunches. | Pre-cache the demo days before the pitch. |

---

## Facts about the build (from the code, not measurements)

- **SDK:** YouVersion platform-sdk-swift 5.7.0.
- **Versions chosen in code:** BSB 3034 (English, and the Malay fallback), CSBS 43 (简体中文) and IRVTam 1899 (Tamil). The P1 rehearsal run confirmed all three are permitted.
- **Malay coverage, from real data only.**
  - On 29 Nov, P1 found 359 permitted versions when called with no language tag.
  - The call with the tag `ms` failed.
  - Valley has no Malay version in code, and treats Malay as having none. The reader is told so.
  - We cite no census or population figures.
- **Deadlines (design constants, not measured speeds).** "Still working…" shows at 4 s, and "failed + Try again" at 10 s in total, through `withDeadline`.
- **Translation pipeline.**
  - Route: app → the `translate` Edge Function → a token-checking proxy and the tunnel (`https://<tunnel>.trycloudflare.com`) → `gemma4:e4b` in Ollama on a team laptop.
  - The model name returned on demo day was not recorded.
  - Engine order on the phone:
    1. Apple's on-device Translation, used only when that language pair is already downloaded on the phone (`LanguageAvailability` status `.installed`), so iOS never covers the page with its download sheet.
    2. Otherwise the server. The code comment names Tamil as a pair Apple does not support. Which pairs were downloaded on the demo phone, and so which engine served each Malay or Chinese text, was not checked.
    3. If both fail, the reader sees the original.
- **Optional hosted fallback.** The Edge Function can fall back to a hosted OpenAI-compatible API if one is configured. If it is, reflection text leaves our machines. Whether it is configured on demo day: not checked. This is a PITCH prep item.
- **Insert-first.** `GroupStore.sendsBeforeTranslating = true`. Translations are patched on afterwards by a realtime UPDATE, and missing ones are retried for about four minutes.
- **Library.**
  - Writes are optimistic, and the phone cache is one file per member.
  - At 04:36 on 29 Nov, a read-only check found the `prayers` and `notes` tables on the live project. The highlights and bookmarks tables, and sync across phones, were not checked.

<a id="what-is-simulated"></a>
## What is simulated

- **Group membership is seeded.** Sarah, Wei and Ah Ma are illustrative personas, in one seeded group.
- **The shared plan is demo content.** "Amados para amar" ("Beloved to love") and María, who shares it, were written by the team in Spanish for the demo.
  - The devotional prose reaches readers by machine translation.
  - Tamil and Malay go through the English machine translation, so they are two machine hops from the Spanish.
  - The Scripture references load from licensed Bibles.
- **Database access is an open demo policy.** Supabase row level security allows any client with the public key to read and write.
- **Translations come from a laptop-hosted model,** reached over a tunnel through the `translate` Edge Function. One laptop is a single point of failure.
- **The Edge prompt is written for reflections, not Scripture.**
- **Reflections that quote Scripture are machine-translated like any other text.** The prompt does not stop this.
- **Plan prose that quotes Scripture is the plan writer's rendering.** It is labelled as such and does not come from a licensed Bible.
- **The Malay and Tamil strings are machine-drafted and unreviewed.** This covers UI strings and plan text.
- **There is no licensed Malay Bible** through our key. Malay readers get BSB in English, with a notice.
- **The personal-library tables use the same open demo policy.**
- **Listen uses the iPhone's built-in voice.** It is not a recorded audio Bible.
- **The streak and badges count only real activity on this phone's calendar.** Nothing is seeded.

<a id="limits"></a>
## Limits

- **Translation**
  - One laptop and one tunnel carry all server translation, so latency depends on them and on the venue network.
  - Translation quality is not rated in any direction. No native reviewer has checked the outputs.
  - The study aid's quality on verses is unknown, because the prompt targets reflections.
  - On comments and prayers, the label reads "Translated from 简体中文 · View original", without the word "machine". The plan overview bar reads "Translated from Spanish · View original", also without "machine". Plan days and the study aid do say "by machine".
  - A plan day's label names the language the plan was written in ("Translated by machine from Spanish"), even when Tamil and Malay went through English.
  - The plan day's machine-translation line shows while a translation is still pending.
- **Coverage**
  - There are four languages, and each person has at most two.
  - There is no licensed Malay Scripture through this key.
- **Content**
  - The plan content is the team's own. Native readers have not reviewed it in Chinese, Malay or Tamil.
  - The paraphrase label relies on curly quotation marks. A quote without them is not labelled, and a quote of a person gets the same cautious label.
  - No Tamil God term is set, and the output mixes கடவுள் and தேவன்.
- **Security**
  - The database rules are open, there is no sign-in, and a member is chosen by the demo persona switcher.
  - The translate function answered HTTP 200 to a placeholder key (laptop check, 07:28, N = 1). While the tunnel is up, anyone with the function URL can use the laptop model.
  - If the hosted fallback is configured, reflection text goes to a third party.
- **Offline**
  - Offline use is on one phone only, with no translation.
  - The offline path was not checked on the phone overnight.
- **Interface, seen in rehearsal and not fixed**
  - Side by side shows stacked blocks, not two columns.
  - Inside the 简体中文 pane, ±2 expands only the Chinese side.
  - "Hide original" sits partly under the composer.
  - The Bahasa Melayu picker value wraps to two lines.
  - On plan days, the floating language button overlaps the text once the page scrolls.
  - The code-review step found that Community may not scroll to a new post from another member.
- **Platform**
  - Highlight paint without sign-in relies on SDK behaviour read from its source, not documented.
  - The SDK reader's "Search" stays in English for a zh-Hans reader.
  - CSBS shows gaps where footnote markers are stripped.
  - The phone may have no Tamil or Chinese voice installed for Listen.
- **Testing**
  - There is no XCTest target.
  - 69 on-device self-checks (Probes > Run self-checks) passed 69 of 69 on the merged build (29 Nov, 06:28–06:41). They check pure functions in DEBUG builds; they are not UI tests.
  - None of these were checked on the device: Reduce Motion, larger Dynamic Type, VoiceOver, or two phones at once.
  - N is small for every probe.
  - Nothing here comes from a week of real use, more than three members, or concurrent posting.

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

<a id="venue-plans"></a>
## Venue plans (NOT YET DONE)

**None of these has happened.** They are ready to run at the venue. Each takes 5–10 minutes. Ask for consent first, record roles only and never names, and quote people verbatim in the [feedback log](#venue-feedback-log). If a plan does not run, its result stays "not run".

| # | Who | Ask or have them do (3–5) | Note down | How it changes the next step |
|---|---|---|---|---|
| V1 H6 hallway tests | Up to 5 attendees, mixed one-language and bilingual | (a) Copy this verse. (b) Read this verse in your other language. (c) After the Malay study aid: "Is this text Scripture?" (d) Post a reflection on a verse. | Success or fail; seconds for (b); where they hesitated; anything they said | If (b) fails, the tile or "Peek in" name is unclear, and we rename it before adding anything. If (c) fails, the study-aid label is changed first. |
| V2 An older Mandarin-only reader | One Chinese-only reader, about 60 or older, with someone present only to help with consent | Open today's reading. Read the verse. Find a family member's reflection and reply. "What does 译自 English · 查看原文 mean to you?" | Where she stops; whether she can read the labels; her text size setting; verbatim words | Sets the order of fixes: large-text layout, the fixed-size plan title, the English error banner. Answers validate-next question 4. |
| V3 Native reviewers (ms, ta, zh) | One native reader per language | Read 5 UI strings and one translated plan day. Mark anything wrong or unnatural. Is "study aid, not Scripture" clear in your language? Which word for God reads right here? | Each flagged string and their wording; the God term they chose | Fixes go into the string tables. The God term goes into the per-church setting proposal. Until then, the Malay and Tamil text stays labelled as unreviewed. |
| V4 The Malay God term (Q9) | A Malay-speaking Christian or pastor from Singapore or Malaysia | "Tuhan" or "Allah" for God, and why? Who should decide for a group? Is a labelled machine study aid acceptable where no licensed Malay Bible exists? | Verbatim answers, with their role | Decides whether a per-group God-term setting comes before anything else, and what the default is. |
| V5 H7 counter | A teammate who did not build the screens, or a volunteer | Take Sarah's screenshots of the five tabs and the verse sheet. Count them using the rule in [EXPERIMENT.md](EXPERIMENT.md#h7). | The count per screen, the counter's role, the date | Any non-zero item is removed or gated before we claim "just as clean". |
| V6 H5 on two phones | Two teammates, two phones, on the venue network | Film both screens. Post 5 reflections in English as Wei and 5 in Chinese as Ah Ma. | For each post: when it appears, when the translation lands, whether "翻译稍后送达" showed, and whether Community scrolled to it | If the post does not appear before its translation, drop the insert-first claim from the pitch. If translations take over 10 s, say so on slide 4. |

## Next experiment

- Native-speaker review of the Malay and Tamil strings, and of the study aid's output quality.
- A week-long group with real families.
- A licensed Malay version, if one becomes available.

<a id="venue-feedback-log"></a>
## Venue feedback log

Entries come only from real people at the venue, given with consent, quoted verbatim and dated. Record the role only, never a name. **The log is empty: no venue session has run yet.**

| Date | Who (role only) | Task | What they did | Verbatim quote | Consent y/n |
|---|---|---|---|---|---|

## Pre-pitch checklist

- [x] The raw probe output from the rehearsal run is pasted into the appendix below (29 Nov, 07:26 phone and 07:29 laptop).
- [x] Every result from that run is filled in, with N, device, network and date. Everything else says "not measured", "not run" or "not checked".
- [ ] Re-run T1 on the venue network, and replace the rehearsal numbers with the venue numbers.
- [ ] H5 on two phones (V6), the H7 count (V5) and the hallway tests (V1), or leave them as "not run".
- [x] No key, project URL or tunnel host appears anywhere in `docs/` or the README.

---

<a id="appendix-raw-probe-output"></a>
## Appendix: Raw probe output

This output is pasted as it came, without editing, from the overnight rehearsal run on 29 Nov 2026. The probe files contain no keys, URLs, Scripture text or comment text.

### 1. Phone probes (ProbeView "Run all" → Export, iPhone 15, 5G, 29 Nov 2026 07:25:59–07:26:56 SGT)

The exported file `probes-20261129-0724.json` (7 results). It is collapsed here because it is long.

<details>
<summary>probes-20261129-0724.json</summary>

```json
[
  {
    "device" : "iPhone (iPhone15,4)",
    "failures" : 2,
    "finishedAt" : "2026-11-28T23:26:01Z",
    "maxMs" : 6,
    "medianMs" : 4,
    "n" : 6,
    "network" : "5G cellular via Cloudflare quick tunnel to laptop model, overnight rehearsal 29 Nov 2026",
    "notes" : [
      "en: tag \"en\" -> 11 permitted versions (6 ms); Valley's version 3034 is in the list; hasNativeVersion=true; language tags returned: en",
      "zh-Hans: tag \"zh\" -> 3 permitted versions (1 ms); Valley's version 43 is in the list; hasNativeVersion=true; language tags returned: zh, zh-Hant-TW",
      "zh-Hans (alternative tag): tag \"zh-Hans\" -> failed (976 ms)",
      "ms: tag \"ms\" -> failed (1072 ms)",
      "ta: tag \"ta\" -> 1 permitted versions (3 ms); Valley's version 1899 is in the list; hasNativeVersion=true; language tags returned: ta",
      "all languages: tag (none) -> 359 permitted versions (4 ms); language tags returned: aab, ahr, ala, alw, anh, anl, aqk, ar, arp, as, asg, auh (+264 more)",
      "zh-Hans: versions returned for tag(s) \"zh\"; apiLanguageTag is currently \"zh\"",
      "Samples are the latency of each successful list call."
    ],
    "osVersion" : "iOS 27.2.1",
    "p90Ms" : 6,
    "probe" : "P1-coverage",
    "samplesMs" : [
      6,
      1,
      3,
      4
    ],
    "startedAt" : "2026-11-28T23:25:59Z",
    "timeouts" : 0
  },
  {
    "device" : "iPhone (iPhone15,4)",
    "failures" : 0,
    "finishedAt" : "2026-11-28T23:26:01Z",
    "maxMs" : 60,
    "medianMs" : 0,
    "n" : 117,
    "network" : "5G cellular via Cloudflare quick tunnel to laptop model, overnight rehearsal 29 Nov 2026",
    "notes" : [
      "39 plan chapters × 3 versions (en 3034, zh-Hans 43, ta 1899)",
      "39 of 39 chapters returned a verse count in every version",
      "Verse-count mismatches: 3",
      "MAT 18: en 34, zh-Hans 35, ta 35",
      "JHN 5: en 46, zh-Hans 47, ta 47",
      "MRK 9: en 48, zh-Hans 50, ta 50",
      "Passages beyond a version's last verse: 0",
      "The first call per version includes downloading its book index; later calls use the SDK's version cache."
    ],
    "osVersion" : "iOS 27.2.1",
    "p90Ms" : 0,
    "probe" : "P2-alignment",
    "samplesMs" : [
      60,
      1,
      38,
      1,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0
    ],
    "startedAt" : "2026-11-28T23:26:01Z",
    "timeouts" : 0
  },
  {
    "device" : "iPhone (iPhone15,4)",
    "failures" : 0,
    "finishedAt" : "2026-11-28T23:26:19Z",
    "maxMs" : 1328,
    "medianMs" : 575,
    "n" : 30,
    "network" : "5G cellular via Cloudflare quick tunnel to laptop model, overnight rehearsal 29 Nov 2026",
    "notes" : [
      "Version 43 (zh-Hans) via VerseText.plain",
      "SDK chapter cache for version 43 cleared before the run (cold)",
      "Refs: ROM 8:28, 2CO 5:17, ISA 43:1, JHN 1:12, 1PE 2:9, EPH 2:10, REV 2:17, MRK 10:13, MAT 11:28, JHN 2:13, LUK 15:3, PSA 23:1, JHN 10:14, MAT 18:12, ISA 53:6, 2TI 2:13, LUK 19:10, PSA 34:18, MAL 3:7, ZEP 3:17, MRK 2:1, JHN 5:1, PSA 147:3, JER 30:17, 1PE 5:10, MAT 9:9, LUK 5:27, ROM 5:8, JHN 11:1, 2CO 12:7",
      "30 samples were the first verse loaded from their chapter in this run; median 575 ms",
      "Other samples reuse a chapter already loaded in this run (SDK memory cache)"
    ],
    "osVersion" : "iOS 27.2.1",
    "p90Ms" : 696,
    "probe" : "P3-licensed-verse-latency",
    "samplesMs" : [
      6,
      592,
      412,
      379,
      588,
      592,
      612,
      372,
      391,
      386,
      456,
      557,
      511,
      549,
      562,
      556,
      1328,
      561,
      589,
      696,
      649,
      652,
      653,
      614,
      689,
      1010,
      474,
      666,
      518,
      1103
    ],
    "startedAt" : "2026-11-28T23:26:01Z",
    "timeouts" : 0
  },
  {
    "device" : "iPhone (iPhone15,4)",
    "failures" : 0,
    "finishedAt" : "2026-11-28T23:26:52Z",
    "maxMs" : 3143,
    "medianMs" : 1250,
    "n" : 20,
    "network" : "5G cellular via Cloudflare quick tunnel to laptop model, overnight rehearsal 29 Nov 2026",
    "notes" : [
      "translate backend: live Supabase Edge Function",
      "Source: 20 distinct BSB (en) verse texts from plan passages via VerseText; 0 source fetches failed (not counted below)",
      "en -> ms, each call inside withDeadline(10 s)",
      "nil (call failed): 0; [:] (empty input \/ no target \/ local backend): 0; reply without the ms key: 0; timeouts: 0",
      "Slowest call of any outcome: 3143 ms; every call ended within 10500 ms: yes",
      "Output quality is not measured here; the translate prompt was written for group reflections, not Scripture."
    ],
    "osVersion" : "iOS 27.2.1",
    "p90Ms" : 2041,
    "probe" : "P4-study-aid-en-ms",
    "samplesMs" : [
      3143,
      1231,
      1943,
      1144,
      1753,
      1269,
      2097,
      1594,
      1179,
      1017,
      1180,
      985,
      1111,
      1779,
      1545,
      1118,
      860,
      939,
      2041,
      1761
    ],
    "startedAt" : "2026-11-28T23:26:19Z",
    "timeouts" : 0
  },
  {
    "device" : "iPhone (iPhone15,4)",
    "failures" : 0,
    "finishedAt" : "2026-11-28T23:26:56Z",
    "maxMs" : 1181,
    "medianMs" : 884,
    "n" : 4,
    "network" : "5G cellular via Cloudflare quick tunnel to laptop model, overnight rehearsal 29 Nov 2026",
    "notes" : [
      "translate backend: live Supabase Edge Function",
      "Source: 4 distinct Chinese texts from GroupStore.comments (4 zh-Hans comments loaded); texts are not logged",
      "Requested N = 10; only 4 distinct Chinese comments were available",
      "zh-Hans -> en, each call inside withDeadline(10 s)",
      "nil (call failed): 0; [:] (empty input \/ no target \/ local backend): 0; reply without the en key: 0; timeouts: 0",
      "Slowest call of any outcome: 1181 ms; every call ended within 10500 ms: yes"
    ],
    "osVersion" : "iOS 27.2.1",
    "p90Ms" : 1181,
    "probe" : "P4b-translate-zh-en",
    "samplesMs" : [
      836,
      931,
      661,
      1181
    ],
    "startedAt" : "2026-11-28T23:26:52Z",
    "timeouts" : 0
  },
  {
    "device" : "iPhone (iPhone15,4)",
    "failures" : 0,
    "finishedAt" : "2026-11-28T23:26:56Z",
    "n" : 1,
    "network" : "5G cellular via Cloudflare quick tunnel to laptop model, overnight rehearsal 29 Nov 2026",
    "notes" : [
      "translate backend: live Supabase Edge Function",
      "Input: ROM 8:28 in BSB",
      "PASS: withDeadline(0.5 s) returned nil after 507 ms, so the failed state is reachable",
      "Timeout latency: 507 ms"
    ],
    "osVersion" : "iOS 27.2.1",
    "probe" : "P4-deadline-drill",
    "samplesMs" : [

    ],
    "startedAt" : "2026-11-28T23:26:56Z",
    "timeouts" : 1
  },
  {
    "device" : "iPhone (iPhone15,4)",
    "failures" : 0,
    "finishedAt" : "2026-11-28T23:26:56Z",
    "maxMs" : 213,
    "medianMs" : 213,
    "n" : 1,
    "network" : "5G cellular via Cloudflare quick tunnel to laptop model, overnight rehearsal 29 Nov 2026",
    "notes" : [
      "translate backend: live Supabase Edge Function",
      "Input: ROM 8:28 in BSB",
      "Cancelled the inner task after 200 ms",
      "PASS: returned nil 213 ms after start (under 1 s), so a cancelled view task never waits for the deadline"
    ],
    "osVersion" : "iOS 27.2.1",
    "p90Ms" : 213,
    "probe" : "P4-cancel-drill",
    "samplesMs" : [
      213
    ],
    "startedAt" : "2026-11-28T23:26:56Z",
    "timeouts" : 0
  }
]
```

</details>

### 2. Laptop translate probe (`scripts/probe_translate.sh -n 20`, home Wi-Fi, 29 Nov 2026 07:29 SGT)

Standard output:

```text
Translate probe: en -> ms, N = 20, network "home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
   1/20  ok              1250 ms  (HTTP 200)
   2/20  ok              1035 ms  (HTTP 200)
   3/20  ok               932 ms  (HTTP 200)
   4/20  ok               803 ms  (HTTP 200)
   5/20  ok               858 ms  (HTTP 200)
   6/20  ok               837 ms  (HTTP 200)
   7/20  ok               722 ms  (HTTP 200)
   8/20  ok               830 ms  (HTTP 200)
   9/20  ok               826 ms  (HTTP 200)
  10/20  ok               726 ms  (HTTP 200)
  11/20  ok               958 ms  (HTTP 200)
  12/20  ok               868 ms  (HTTP 200)
  13/20  ok               818 ms  (HTTP 200)
  14/20  ok               881 ms  (HTTP 200)
  15/20  ok               773 ms  (HTTP 200)
  16/20  ok               836 ms  (HTTP 200)
  17/20  ok               762 ms  (HTTP 200)
  18/20  ok               904 ms  (HTTP 200)
  19/20  ok               975 ms  (HTTP 200)
  20/20  ok               630 ms  (HTTP 200)

Date:      2026-11-29 07:29 +08
Machine:   arm64, macOS 27.2.1 (laptop, not the phone)
Network:   home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026
Direction: en -> ms
N:         20 (successful: 20)
Median:    837 ms
p90:       975 ms
Max:       1250 ms
Failures:  0
Timeouts:  0 (curl --max-time 15)
Note:      the first successful call (1250 ms) may include a cold start; it is in the stats.
Stats are over successful calls only (HTTP 200). CSV: out/translate-20261128-232910.csv
```

CSV, `translate-20261128-232910.csv` (the file name is in UTC):

```csv
run_index,started_at_utc,source_lang,target_langs,http_code,curl_exit,time_ms,outcome,network_label
1,2026-11-28T23:29:10Z,en,"ms",200,0,1250,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
2,2026-11-28T23:29:11Z,en,"ms",200,0,1035,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
3,2026-11-28T23:29:12Z,en,"ms",200,0,932,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
4,2026-11-28T23:29:13Z,en,"ms",200,0,803,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
5,2026-11-28T23:29:14Z,en,"ms",200,0,858,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
6,2026-11-28T23:29:15Z,en,"ms",200,0,837,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
7,2026-11-28T23:29:16Z,en,"ms",200,0,722,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
8,2026-11-28T23:29:17Z,en,"ms",200,0,830,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
9,2026-11-28T23:29:18Z,en,"ms",200,0,826,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
10,2026-11-28T23:29:18Z,en,"ms",200,0,726,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
11,2026-11-28T23:29:19Z,en,"ms",200,0,958,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
12,2026-11-28T23:29:20Z,en,"ms",200,0,868,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
13,2026-11-28T23:29:21Z,en,"ms",200,0,818,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
14,2026-11-28T23:29:22Z,en,"ms",200,0,881,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
15,2026-11-28T23:29:23Z,en,"ms",200,0,773,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
16,2026-11-28T23:29:24Z,en,"ms",200,0,836,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
17,2026-11-28T23:29:24Z,en,"ms",200,0,762,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
18,2026-11-28T23:29:25Z,en,"ms",200,0,904,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
19,2026-11-28T23:29:26Z,en,"ms",200,0,975,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
20,2026-11-28T23:29:27Z,en,"ms",200,0,630,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026"
```

### 3. Placeholder-key check (one call, 29 Nov 2026 07:28:50 SGT)

One call sent with a placeholder key in place of the app key, to see whether the function checks the key. It answered HTTP 200. See [Limits](#limits).

```csv
run_index,started_at_utc,source_lang,target_langs,http_code,curl_exit,time_ms,outcome,network_label
1,2026-11-28T23:28:50Z,en,"ms",200,0,1876,ok,"home Wi-Fi via Cloudflare quick tunnel, overnight rehearsal 29 Nov 2026 (placeholder-key check)"
```
