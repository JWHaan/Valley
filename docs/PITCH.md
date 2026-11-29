# Pitch: Valley

Challenge 4, "One Bible, Many Languages". This page is for the presenters and for judges who want the script behind the demo. The companion docs are [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md), [EXPERIMENT.md](EXPERIMENT.md) and [EVIDENCE.md](EVIDENCE.md).

**Numbers rule.**
- **Where the numbers come from.** The only measured numbers on this page come from one overnight rehearsal run of task T1: the demo iPhone 15, on 5G, 29 Nov 2026, 07:26 SGT. Each number is quoted with those conditions, and the raw output is in [EVIDENCE.md](EVIDENCE.md#appendix-raw-probe-output).
- **Re-run T1 on the venue network before the pitch.** If it runs, the venue numbers replace these. If it does not, say "overnight rehearsal, on 5G", never "at the venue".
- **Anything EVIDENCE marks "not measured"** is read out as "not measured".
- **Times in the script** are a speaking plan, not measurements.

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

- [ ] **Reset the demo data.**
  - Use the reset SQL at the bottom of the first migration. Run it in the Supabase dashboard, and never commit it with keys.
  - It deletes every group comment except two seeded ones. That clears the leftover overnight test posts ("Hi", "嗨" and the rehearsal posts), but it also deletes Ah Ma's seeded "Meet Jesus" Day 1 reflection (`cccccccc-…-000000000101`).
  - Re-run that insert from `20261128120000_multi_plan.sql`, then check Community on both phones.
- [ ] Confirm that Wei's heart language is 简体中文 (the overnight run left it there), and set the shared plan's reading language you want to open with.
- [ ] **Re-run task T1 on the venue network** ([EXPERIMENT.md](EXPERIMENT.md#task-t1)).
  - It ran once overnight on 5G. The venue run replaces those numbers in [EVIDENCE.md](EVIDENCE.md) and on slide 4.
  - If it cannot run, quote the rehearsal numbers with their conditions.
- [ ] Confirm that the laptop model, proxy and tunnel are running and the laptop stays awake. Never put the tunnel host on a slide: it is `https://<tunnel>.trycloudflare.com` in every document.
- [ ] **Check whether the Edge Function's hosted fallback is configured.** Look at the secret names only, and never print a value. If it is configured, reflection text can leave our machines, so say so on slide 5.
- [ ] **Pre-cache the demo plan days.** On both phones, open the shared plan's Days 1–3 in each language you will show, and wait until each is translated. Overnight, a fresh Tamil day took about 35 s. A Malay day was there when checked after 50 s, but when it arrived was not recorded. A cached day opened in about 2 s or less. Translations persist across relaunches.
- [ ] **Two-phone H5 run** ([EVIDENCE.md V6](EVIDENCE.md#venue-plans)).
  - Film both screens while you post 5 reflections each way on the venue network.
  - For each post, note when it appears, when its translation lands, and whether Community scrolled to it.
  - This is the only way to see "翻译稍后送达". On one phone it was never seen.
- [ ] **Record backup clips on the venue network** (section 5):
  - the whole 3-minute run on two phones;
  - the Malay study-aid beat on its own;
  - a plan day switching to 简体中文.
- [ ] Get Sarah's screenshots counted for H7 by someone other than the screen's author.

---

## 3. The 3-minute script (two phones, live)

| Time (plan) | Phone | Do | The audience sees | Say |
|---|---|---|---|---|
| 0:00–0:25 | B | Ah Ma opens Valley on Home. | "今天 · 第1天", the greeting, and who has read today. Every Valley label is in Chinese. | "Ah Ma reads only Chinese. Her app speaks Chinese from the first screen." |
| 0:25–0:40 | B | She taps a verse. | The sheet shows the colour row and 标记 · 复制 · 分享 · 图片 · 笔记 · 收藏 · 对照 · 祷告 · 写感想, with no language tile. | "Clean for one-language readers. Nothing here is about languages." |
| 0:40–1:05 | A | Wei, Bible tab, Romans 8:28. She taps the verse, and a small drawer opens. She taps **Peek in 简体中文**. | The same verse from a licensed Chinese Bible (CSBS) appears in place under the English, with its abbreviation and copyright line. | "One extra button, named after her other language. Scripture comes only from a licensed Bible, never from a machine." |
| 1:05–1:20 | A | **All actions**, then Compare. | The full sheet ("Selected: Romans 8:28 · BSB", with a 简体中文 tile), then ±2 verses interleaved, English then Chinese, both licensed. "Side by side" currently shows stacked blocks rather than columns, so skip it unless there is time. | "Compare keeps both licensed Bibles next to each other, without losing her place." |
| 1:20–1:35 | A | Reflect. Wei writes one line in English and posts it. | The Community composer opens with the chip "Reflecting on Romans 8:28". | "She reflects straight from the verse." |
| 1:35–2:00 | B | Wait on Community, resting at the top (or at the newest post), and don't touch the screen. The new post should scroll into view by itself; this was checked on one phone only, so if it stays below the fold, scroll to the bottom. | Wei's reflection appears. If its translation has not landed yet, it says "翻译稍后送达" first; it may already be translated. The original is one tap away. Ah Ma taps the verse chip and sees the verse in her own licensed Chinese Bible, and nothing else. | "It is built to post first and translate after, so nobody waits. The verse chip opens her Bible, not a translation." |
| 2:00–2:20 | B → A | Ah Ma replies in Chinese. | On phone A it arrives in English with "Translated from 简体中文 · View original". Wei taps View original. | "Ah Ma's reply, like her shared prayers, reaches Wei by machine translation, so Wei can pray for her. Scripture is never machine-translated. Her own words are never changed in front of her, and the original is one tap away." |
| 2:20–2:50 | A | You > Profile > Languages: set "Language I pray in" to Bahasa Melayu, then tap a verse in the Bible tab. With Malay there is no peek drawer, so the tap opens the full sheet. | "What this changes" updates live. The tile now says **Translate**. The pane says "No licensed Bahasa Melayu Bible is available yet. You're reading BSB.", above a dashed panel labelled "Machine translation · study aid, not Scripture". | "Where no licensed Bible exists, we say so, and the machine text is labelled as a study aid, not Scripture." Off stage, set it back to 简体中文. |
| 2:50–3:00 | none | Slide 4. | The evidence slide. | "Here is what we measured, and what we did not." |

If a step fails live, say what the screen shows ("Still working…", then "Try again" after 10 s), and move on. Those visible states are part of the design.

---

## 4. Six slides

### Slide 1: One family, three languages, one group

- **On the slide:** Day 1 of one plan. Ah Ma (简体中文), Wei (English + 简体中文), Sarah (English). One group, three Bibles, no switchers. Label each persona "illustrative persona". Optional context, quoted and attributed to the challenge brief: "Many people in Asia study and work in one language but pray, grieve or feel most understood in another."
- **Second use case, an explored direction:** María (illustrative persona) shares her Spanish plan "Amados para amar" ("Beloved to love") with the group, and each member opens it in their own language from "Read this plan in".
  - The devotional prose is machine-translated and labelled "Translated by machine from Spanish · View original".
  - The Scripture loads from each reader's licensed Bible.
- **Speaker notes:** These are illustrative personas, not interviewees. The problem is the brief's: switching languages means leaving the passage, plans are split by language, and multilingual features clutter the app for one-language readers.
  - Say plainly that María's plan is demo content the team wrote.
  - Tamil and Malay readers get it through the English translation, so they are two machine hops from the Spanish.
  - Do not quote any population statistic unless it carries a named public source and year.

### Slide 2: Same shell, four seams

- **On the slide:** Home · Bible · Plans · Discover · You. Four seams: verse, plan, profile, group. The C3 sentence, verbatim:

  > "We kept the shell you already ship, on purpose, to show that this needs no new navigation, no new tab and no language switcher. Everything new appears because of one profile question."

- **Speaker notes:**
  - **Verse.** In the Bible tab, a tap opens a small drawer with "Peek in 简体中文", which shows the licensed verse in place with its copyright. "All actions" opens the full sheet, which has one extra tile.
  - **Plan.** A "Read this plan in" menu sits on each plan day, and marks every language Original or Translated. It shows for bilingual readers, and for anyone opening a plan not written in their language. The choice is remembered per member.
  - **How plan text is translated.** Apple's on-device Translation first, when that language pair is installed, then our server, and otherwise the original text.
  - **Profile.** "What this changes" states the consequences in plain words.
  - **Group.** Reflections post at once and translate in the background. The layout follows the structure of the app judges know, with our own name, icon, assets and SF Symbols.

### Slide 3: The honesty rule

- **On the slide:** Licensed first. Study aid labelled. Nothing new for one-language readers.
- **Speaker notes:** Scripture comes only from a licensed version, with its abbreviation and copyright. Where there is none (Malay), the reader is told, and any machine text sits in a dashed panel labelled "Machine translation · study aid, not Scripture", with no Copy or Share. Scripture quoted inside plan prose carries "Any Scripture quoted here is the plan writer's rendering, not from a licensed Bible." A one-language reader sees no language tile, tag or count.
  - **One exception:** a plan written in another language, such as María's Spanish plan. There the "Read this plan in" button appears, because without it she could not read the plan.
  - **Be exact about the labels.** Plan days and the study aid say "by machine". Comments, prayers and the plan overview say "Translated from …", without the word "machine".

### Slide 4: Evidence

- **On the slide:** one row per probe, each with N, device, network and date, and "not measured" where a probe did not run. Keep the unflattering rows. Title the rows "Overnight rehearsal · iPhone 15 · 5G · 29 Nov 2026", unless the venue run replaces them.
  - **P1 coverage:**
    - en: 11 permitted, including BSB.
    - `zh`: 3, including CSBS.
    - ta: 1 (IRVTam).
    - No tag: 359.
    - The `zh-Hans` and `ms` calls failed.
  - **P3 licensed verse (CSBS, cold cache):** median 575 ms, p90 696 ms, max 1328 ms, 0 failures, N = 30.
  - **P4 study aid en → ms:** median 1250 ms, p90 2041 ms, max 3143 ms. 0 failures and 0 timeouts; the deadline and cancel drills passed; N = 20. Quality not rated.
  - **Two-phone reflection (H5):** not measured.
  - **H7 count on Sarah's screenshots:** not counted.
  - **Venue feedback:** none yet.
  - **Team observations on device** (engineering, not user research): script drift, Traditional characters, bracketed glosses, "Juan" left in Chinese, and the guard each one led to ([EVIDENCE.md](EVIDENCE.md#team-observations)).
- **Speaker notes:** Read only what [EVIDENCE.md](EVIDENCE.md) says, with its N and conditions. Say "overnight rehearsal, on 5G" with every number unless the venue run replaced it. Laptop probe numbers describe the server path only, so never present them as the phone experience. "None observed in N" is not "never".

### Slide 5: Limits and what is simulated

- **On the slide:** Illustrative personas (seeded). Open demo database rules. The translator is a laptop-hosted model reached over a tunnel. No licensed Malay Bible, so Malay readers get BSB. Malay and Tamil strings are unreviewed. Listen uses the device voice, not a recorded Bible. The shared Spanish plan is team-written demo content. The prayers and notes tables exist on the live project, but cross-phone library sync was not checked. **Reflections that quote Scripture are machine-translated like any other reflection.**
- **Speaker notes:** The full list is in [EVIDENCE.md](EVIDENCE.md#what-is-simulated).
  - **Say the Scripture-in-reflections limit out loud.** The translator prompt is written for reflections, and it does not stop a quoted verse inside a reflection from being machine-translated with the rest.
  - **If asked about security:** the database rules are open for the demo, and in one check the translate function accepted a placeholder key.

### Slide 6: Validate next, the next experiment and the ask

- **On the slide:** Three or four questions from the validate-next list (full list in [EXPERIMENT.md](EXPERIMENT.md#validate-next)). The next experiment. The ask.
  - Does the bilingual member feel relieved of interpreting, or does she now check the machine's work instead?
  - Do one-language members notice any difference at all?
  - For Malay-speaking Christians, which terms for God ("Tuhan" or "Allah") and which versions are acceptable, and who should decide for a group?
  - Is a labelled machine study aid acceptable at all where no licensed version exists?
  - **Next experiment:** native-speaker review of the ms/ta strings and of study-aid quality; a week-long group with real families; a licensed Malay version if one becomes available.
  - **Next step, not built:** "Praying for you", so a member can tell another that they prayed for her request. It needs a new database table.
  - **Next step, not built:** a per-group choice of the word for God. 神 and Tuhan are demo defaults in the translator prompt; each church should choose its own (question 9). No Tamil term is set yet.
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
- Any outcome, such as families praying more or feeling closer. We have measured none.
- That María's plan is a published plan or real user content. The team wrote it for the demo.
- That P1 showed "no Malay Bible". The `ms` call failed; it did not come back empty.
