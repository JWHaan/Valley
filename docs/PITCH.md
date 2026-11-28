# Pitch: Valley

Challenge 4, "One Bible, Many Languages". This page is for the presenters and for judges who want the script behind the demo. The companion docs are [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md), [EXPERIMENT.md](EXPERIMENT.md) and [EVIDENCE.md](EVIDENCE.md).

**Numbers rule.** This page contains no measured numbers. Every result is a placeholder such as `[[RESULT: P3 median ms · N=30 · device · network · date]]` until task T1 fills it from the probe output in [EVIDENCE.md](EVIDENCE.md). Any placeholder still unfilled when the pitch starts is read out as "not measured". Times in the script below are a speaking plan, not measurements.

---

## 1. Who is on stage

Sarah, Wei and Ah Ma are **illustrative personas**, not research participants. They have no ages, churches or quotes. They make concrete the situation the challenge brief describes.

| Phone | Illustrative persona | Profile | Role in the demo |
|---|---|---|---|
| A | Wei (illustrative persona) | reads in English, prays in 简体中文 | the bilingual reader |
| B | Ah Ma (illustrative persona) | 简体中文 only | the one-language reader |
| none | Sarah (illustrative persona) | English only | told, not switched. Her screenshots (H7) go on slide 4. |

Phone B shows the one-language claim live: Ah Ma's phone is as clean as Sarah's. Shaking a phone to switch personas is an off-stage backup only.

## 2. Demo prep (Evan, 29 Nov morning)

- [ ] Reset the seeded check-ins and demo comments with the reset SQL at the bottom of the first migration. Run it in the Supabase dashboard, and never commit it with keys.
- [ ] Confirm that Wei's heart language is 简体中文.
- [ ] Run task T1 ([EXPERIMENT.md](EXPERIMENT.md#task-t1)) and fill the placeholders in [EVIDENCE.md](EVIDENCE.md).
- [ ] Confirm that the laptop model, proxy and tunnel are running and the laptop stays awake. Never put the tunnel host on a slide: it is `https://<tunnel>.trycloudflare.com` in every document.
- [ ] Record the backup clip on the venue network (section 5).
- [ ] Get Sarah's screenshots counted for H7 by someone other than the screen's author.

---

## 3. The 3-minute script (two phones, live)

| Time (plan) | Phone | Do | The audience sees | Say |
|---|---|---|---|---|
| 0:00–0:25 | B | Ah Ma opens Valley on Home. | "今天 · 第1天", the greeting, and who has read today. Every Valley label is in Chinese. | "Ah Ma reads only Chinese. Her app speaks Chinese from the first screen." |
| 0:25–0:40 | B | She taps a verse. | The sheet shows the colour row and 标记 · 复制 · 分享 · 图片 · 笔记 · 收藏 · 对照 · 祷告 · 写感想, with no language tile. | "Clean for one-language readers. Nothing here is about languages." |
| 0:40–1:05 | A | Wei, Bible tab, Romans 8:28. She taps the verse, then the **简体中文** tile. | "Selected: Romans 8:28 · BSB", then the same verse from a licensed Chinese Bible, with its abbreviation and copyright. | "One extra tile, named after her other language. Scripture comes only from a licensed Bible, never from a machine." |
| 1:05–1:20 | A | Compare. | ±2 verses interleaved, English then Chinese. Then "Side by side" for five verses either side, both licensed. If side by side is cut, skip it. | "Compare keeps both licensed Bibles next to each other, without losing her place." |
| 1:20–1:35 | A | Reflect. Wei writes one line in English and posts it. | The Community composer opens with the chip "Reflecting on Romans 8:28". | "She reflects straight from the verse." |
| 1:35–2:00 | B | Wait on Community. | Wei's reflection arrives at once with "翻译稍后送达", then the Chinese translation lands. The original is one tap away. Ah Ma taps the verse chip and sees the verse in her own licensed Chinese Bible, and nothing else. | "It posts first and translates after, so nobody waits. The verse chip opens her Bible, not a translation." |
| 2:00–2:20 | B → A | Ah Ma replies in Chinese. | On phone A it arrives in English with "Translated from 简体中文 · View original". Wei taps View original. | "Her own words are never changed in front of her, and the original is always one tap away." |
| 2:20–2:50 | A | You > Profile > Languages: set "Language I pray in" to Bahasa Melayu, then tap a verse in the Bible tab. | "What this changes" updates live. The tile now says **Translate**. The pane says "No licensed Bahasa Melayu Bible is available yet. You're reading BSB.", above a dashed panel labelled "Machine translation · study aid, not Scripture". | "Where no licensed Bible exists, we say so, and the machine text is labelled as a study aid, not Scripture." Off stage, set it back to 简体中文. |
| 2:50–3:00 | none | Slide 4. | The evidence slide. | "Here is what we measured, and what we did not." |

If a step fails live, say what the screen shows ("Still working…", then "Try again" after 10 s), and move on. Those visible states are part of the design.

---

## 4. Six slides

### Slide 1: One family, three languages, one group

- **On the slide:** Day 1 of one plan. Ah Ma (简体中文), Wei (English + 简体中文), Sarah (English). One group, three Bibles, no switchers. Label each persona "illustrative persona". Optional context, quoted and attributed to the challenge brief: "Many people in Asia study and work in one language but pray, grieve or feel most understood in another."
- **Speaker notes:** These are illustrative personas, not interviewees. The problem is the brief's: switching languages means leaving the passage, plans are split by language, and multilingual features clutter the app for one-language readers. Do not quote any population statistic unless it carries a named public source and year.

### Slide 2: Same shell, four seams

- **On the slide:** Home · Bible · Plans · Discover · You. Four seams: verse, plan, profile, group. The C3 sentence, verbatim:

  > "We kept the shell you already ship, on purpose, to show that this needs no new navigation, no new tab and no language switcher. Everything new appears because of one profile question."

- **Speaker notes:** Verse: one extra tile on the verse sheet. Plan: the bilingual pill appears only for bilingual readers and is remembered per person. Profile: "What this changes" states the consequences in plain words. Group: reflections post at once and translate in the background. The layout follows the structure of the app judges know, with our own name, icon, assets and SF Symbols.

### Slide 3: The honesty rule

- **On the slide:** Licensed first. Study aid labelled. Nothing new for one-language readers.
- **Speaker notes:** Scripture comes only from a licensed version, with its abbreviation and copyright. Where there is none (Malay), the reader is told, and any machine text sits in a dashed panel labelled "Machine translation · study aid, not Scripture", with no Copy or Share. Scripture quoted inside plan prose carries "Any Scripture quoted here is the plan writer's rendering, not from a licensed Bible." A one-language reader sees no language tile, pill, tag or count.

### Slide 4: Evidence

- **On the slide:** One row per probe, each with N, device, network and date, and "not measured" where a probe did not run. Keep the unflattering rows. Then Sarah's screenshots with the H7 count.
  - P1 coverage: `[[RESULT: P1 permitted versions per tag (en, zh, zh-Hans, ms, ta) · device · network · date]]`
  - P3 licensed verse: `[[RESULT: P3 median ms / p90 ms · N=30 · device · network · date]]`
  - P4 study aid: `[[RESULT: P4 median ms / p90 ms, failures, timeouts · N=20 · device · network · date]]`
  - Two-phone reflection: `[[RESULT: H5 appear-before-translation count and translation-arrival times · N=5 each way · devices · network · date]]`
  - H7: `[[RESULT: H7 affordance count on Sarah's screenshots · counted by (role) · date]]`
  - Venue feedback: `[FEEDBACK SESSION n: pending]`
- **Speaker notes:** Read only what [EVIDENCE.md](EVIDENCE.md) says, with its N and conditions. Laptop probe numbers describe the server path only, so never present them as the phone experience. "None observed in N" is not "never".

### Slide 5: Limits and what is simulated

- **On the slide:** Illustrative personas (seeded). Open demo database rules. The translator is a laptop-hosted model reached over a tunnel. No licensed Malay Bible, so Malay readers get BSB. Malay and Tamil strings are unreviewed. Listen uses the device voice, not a recorded Bible. The library is phone-only until the migration runs. **Reflections that quote Scripture are machine-translated like any other reflection.**
- **Speaker notes:** The full list is in [EVIDENCE.md](EVIDENCE.md#what-is-simulated). Say the Scripture-in-reflections limit out loud: the translator prompt is written for reflections, and it does not stop a quoted verse inside a reflection from being machine-translated with the rest.

### Slide 6: Validate next, the next experiment and the ask

- **On the slide:** Three or four questions from the validate-next list (full list in [EXPERIMENT.md](EXPERIMENT.md#validate-next)). The next experiment. The ask.
  - Does the bilingual member feel relieved of interpreting, or does she now check the machine's work instead?
  - Do one-language members notice any difference at all?
  - For Malay-speaking Christians, which terms for God ("Tuhan" or "Allah") and which versions are acceptable, and who should decide for a group?
  - Is a labelled machine study aid acceptable at all where no licensed version exists?
  - **Next experiment:** native-speaker review of the ms/ta strings and of study-aid quality; a week-long group with real families; a licensed Malay version if one becomes available.
  - **The ask:** a licensed Malay Bible, and native review of the Malay and Tamil text.
- **Speaker notes:** Only real users can answer these questions, and we have not asked them yet. Close with the one-sentence next step: run one real mixed-language cell group through one seven-day plan, with the translator on a small always-on machine.

---

## 5. Backup plan

| Problem | Do this |
|---|---|
| Venue Wi-Fi blocks the tunnel, or translation stalls | Switch both phones to the team hotspot. The verse sheet, licensed text and Compare still work. Translation shows "Translation on its way" and then arrives, or the reflection stays readable in its original language. |
| Realtime does not reach phone B | Play the pre-recorded two-phone clip, recorded after integration on the venue network, from the moment it failed. Say that it is a recording. |
| A phone crashes or will not launch | Use one phone. Off stage, shake to switch persona (or triple-tap the version row in Settings) between Wei and Ah Ma. Never switch personas in front of the judges as the main demo. |
| The laptop model is down | Say so. Show the dashed study-aid panel reaching "Try again" at 10 s. That proves the failure state, not the translation. |
| The library tables are missing | Highlights, saves, notes and prayers still work on the phone, with "Saved on this phone only". Do not claim cross-phone library sync. |

---

## 6. Rubric map (C1–C5 → demo moment)

| Criterion | What judges look for at level 5 | Demo moment | Doc |
|---|---|---|---|
| C1 Problem Solution Fit | a clear need, concrete use cases, what to validate next | Slide 1. Steps 0:40 (Wei reads the verse in her heart language without leaving the passage) and 1:35 (Ah Ma takes part in Chinese). Slide 6. | [EXPERIMENT.md](EXPERIMENT.md) |
| C2 Faith in Action | specific choices that honour God and love the neighbour | 0:40 (licensed Scripture only), 2:00 (her words unchanged, original one tap away), 2:20 (Malay gap stated honestly). Slide 3. | [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md) |
| C3 Inventiveness & Exploration | a bold idea, honest uncertainty, a next experiment | Slide 2 (C3 sentence: no new navigation, everything follows one profile question). 2:20 ("What this changes" updates live). Slide 6. | [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md) |
| C4 Technical Proof of Concept | the central assumption tested, results, limits, next step | 1:20–2:20 live across two phones (insert-first, realtime, translation). Slides 4 and 5. | [EVIDENCE.md](EVIDENCE.md) |
| C5 Human-Centred Experience | a coherent journey, dignity, access | 0:00–0:40 (Ah Ma's phone in Chinese, nothing extra). Sarah's screenshots (H7). | [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md), [EVIDENCE.md](EVIDENCE.md) |

## 7. Required statements → slide

| Statement | Slide | Also in |
|---|---|---|
| The C3 sentence: "We kept the shell you already ship, on purpose, to show that this needs no new navigation, no new tab and no language switcher. Everything new appears because of one profile question." | 2 | [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md#same-shell-four-seams) |
| "illustrative persona" on Sarah, Wei and Ah Ma | 1 (and wherever they appear) | all four docs |
| The validate-next list | 6 | [EXPERIMENT.md](EXPERIMENT.md#validate-next), [EVIDENCE.md](EVIDENCE.md#validate-next) |
| "Reflections that quote Scripture are machine-translated like any other reflection." | 5 | [EVIDENCE.md](EVIDENCE.md#what-is-simulated) |

## 8. Never say

- "AI-powered Bible translation". The model translates people's reflections, not Scripture.
- Any number that is not in [EVIDENCE.md](EVIDENCE.md) with its N, device, network and date.
- Any tap or step count for YouVersion's own app.
- Any user quote that a real person did not say at the venue, with consent.
- "Works offline", unless you add that offline use is on one phone only, with no translation.
- "Four languages", unless you add that one of them (Malay) has no licensed Bible through our key.
