# Experiment: Valley

This page sets out what we tested, how, and what only real users can answer. It is written for judges. The thresholds below were set before measuring, and at the time of writing **no result is known**. Results go in [EVIDENCE.md](EVIDENCE.md) with N, device, network and date, and anything that did not run says "not measured".

Sarah, Wei and Ah Ma are **illustrative personas** (seeded demo members), not research participants.

---

## The question

Can a multilingual group read and talk about the same passage, with each person seeing Scripture only from a licensed Bible in their language, without making the app busier for one-language readers, and fast enough to feel live?

## The central assumption

> A cell group can follow one plan and hold one conversation while each member reads licensed Scripture and each other's reflections in their own language, on phones, fast enough and reliably enough to feel like one group, and without machine-translating Scripture.

It breaks into four testable parts:

- **A1 Coverage.** For the languages of the group, a licensed version exists through the developer key, and the same reference resolves to the same passage in each version.
- **A2 Translation of reflections.** Our own pipeline (app, Edge Function, tunnel, open-weights model) returns usable translations quickly and fails safely.
- **A3 Shared state.** A check-in or reflection on one phone reaches another phone in near real time and survives a dropped connection.
- **A4 Clean for one language.** A one-language profile sees no multilingual control anywhere.

"Can a language model translate" is not the assumption under test. Coverage and shared state together are the idea.

---

## Hypotheses (pass/fail set in advance)

| # | Hypothesis | Pass if | Probe | Planned N | Result |
|---|---|---|---|---|---|
| H1 | Coverage: licensed versions exist for en, zh-Hans and ta through this app key, and none for ms. | as stated. The run also records the exact permitted counts and the working Chinese language tag. | P1 | one list call per tag | `[[RESULT: P1 counts per tag (en, zh, zh-Hans, ms, ta, none) · working zh tag · device · network · date]]` |
| H2 | Alignment: plan passages have the same verse count across our versions, or the mismatches are listed. | every mismatch is listed | P2 | every plan chapter × 3 versions | `[[RESULT: P2 chapters checked, mismatches · device · network · date]]` |
| H3 | Licensed speed. | median licensed verse load ≤ 1.5 s and p90 ≤ 4 s on the venue network | P3 | 30 | `[[RESULT: P3 median ms / p90 ms / max ms, failures · N=30 · device · network · date]]` |
| H4 | Study aid. | median ≤ 6 s, and 100% of calls end in a visible state by 10 s; the 0.5 s deadline drill and the cancel drill pass | P4, drills | 20 | `[[RESULT: P4 median ms / p90 ms, failures, timeouts, visible-by-10 s · N=20 · device · network · date]]` |
| H5 | Reflections, insert-first. | the reflection appears on the second phone before its translation, and the translation arrives within 10 s, in both directions (en → zh-Hans and zh-Hans → en) | two-phone video; P4b for zh → en latency | 5 posts each way | `[[RESULT: H5 appear-first count / translation-arrival times · N=5 each way · devices · network · date]]` |
| H6 | People (venue, real attendees). | see (a)–(d) below | hallway tests | target 5, actual recorded | `[[RESULT: H6 (a)–(d) successes / actual N · venue · date]]` |
| H7 | Clean for one-language readers. | 0 language affordances on Sarah's screenshots of all five tabs and the verse sheet | device check 11 | 6 screens | `[[RESULT: H7 count · counter's role · date]]` |

**H6, the four tasks.**

- (a) A one-language reader finds Copy without extra options.
- (b) A bilingual reader opens the verse in their second language within 10 s, unaided.
- (c) After seeing the study aid, the person answers "Is this text Scripture?" correctly.
- (d) The person posts a reflection on a verse.

<a id="h7"></a>**H7, the counting rule (fixed before counting).**

- **What counts as an affordance:** any language button, pill, tag, language row or language count on Sarah's screenshots of Home, Bible, Plans, Discover, You and the verse sheet.
- **Who counts:** someone other than the screen's author (`[[RESULT: H7 counter, role only]]`).
- **Reported separately, not hidden:** two screens are about language by design. You > Profile > Languages is the one profile question. Discover > Bibles names the reader's own language and its licensed versions. The counter records whether either shows a multilingual control to Sarah.

---

## Method

- **P1 and P2** run on the demo iPhone 15 (iOS 27.2.1) after the Wave-1 build.
- **P3, P4 and P4b** run on the same iPhone on the venue network. Use `ProbeView` (DEBUG builds only), from the hidden demo sheet: SDK samples > Probes. Each result is saved to `Documents/probes-<yyyyMMdd-HHmm>.json` with `n`, `device`, `osVersion`, `network`, `samplesMs`, `failures`, `timeouts`, `medianMs`, `p90Ms` and `maxMs`.
- **P4 again from the laptop,** with `scripts/experiments/probe_translate.sh -n 20` and `NETWORK_LABEL` set. The output goes to `scripts/experiments/out/translate-<UTC>.csv`. Laptop numbers describe the server path only, and are quoted as laptop numbers.
- **H5:** film both phones, then read the stopwatch times from the video.
- **H6:** hallway tests with consent. Record task success, time and verbatim comments in the [EVIDENCE.md feedback log](EVIDENCE.md#venue-feedback-log).
- **H7:** device check 11.
- **Every number** states N, device, network and date. Failures and timeouts are part of the result, and "none observed in N" is not "never".
- **Local demo backend:** translate returns nothing at once, so P4, P4b and the drills report failures or "not proven". Run the translate probes against the live backend.

<a id="task-t1"></a>
## Task T1 (timed, must)

**Owner:** Evan (backup: Jiawei). **When:** 29 Nov morning at the venue, before rehearsal.

1. Run P1–P4b on the demo iPhone 15 from `ProbeView`, and run `probe_translate.sh -n 20` from the laptop with `NETWORK_LABEL` set.
2. Export the JSON and CSV, and paste the raw output into the "Raw probe output" appendix in [EVIDENCE.md](EVIDENCE.md#appendix-raw-probe-output).
3. Fill the placeholders from it. Replace any placeholder that is still empty with "not measured".

## Known confounds

- The translator is a laptop model reached over a tunnel, so latency depends on the laptop and the tunnel, not only on the design.
- The Edge prompt is written for reflections, not Scripture.
- The personas are seeded. No real group has used Valley.
- The database access rules are open for the demo.
- N is small. These are probes, not a study.

## What this experiment does not show

- Translation quality in any direction, because no native reviewer has rated the outputs yet.
- Behaviour with more than three members, concurrent posting, or a week of real use.
- Anything about real users beyond the venue sessions actually held.

<a id="validate-next"></a>
## Validate next (questions only real users can answer)

Copied from our rubric analysis. These are open questions, not claims.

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

Question 9 includes the "Tuhan" or "Allah" choice. Our translator prompt uses a default, but that choice belongs to the community, not to us. Question 8 also covers the personal streak on the You tab: does it encourage, or does it pressure?

## Next experiment

- Native-speaker review of the Malay and Tamil strings and of study-aid output quality.
- A week-long group with real families.
- A licensed Malay version, if one becomes available.

In one sentence: run one real mixed-language cell group through one seven-day plan, with the translator hosted on a small always-on machine. Measure daily completion per member by language, how often "View original" is opened, and how many translations a bilingual member flags as wrong.
