# Design rationale: Valley

This page explains why Valley looks and behaves the way it does. It is written for judges and teammates. Each choice below names the code that carries it, so it can be checked against the build. Evidence and limits are in [EVIDENCE.md](EVIDENCE.md), and the experiment is in [EXPERIMENT.md](EXPERIMENT.md).

Sarah, Wei and Ah Ma are **illustrative personas**, not research participants.

---

## Same shell, four seams

Valley keeps the familiar Bible-app shell (Home, Bible, Plans, Discover, You). It adds four seams where a second language helps and never gets in the way:

> "We kept the shell you already ship, on purpose, to show that this needs no new navigation, no new tab and no language switcher. Everything new appears because of one profile question."

The profile question is "Which languages do you live in?", split into "I read in" and "I pray in" (`LanguageProfile`, `TranslateTarget.resolve`). Each seam reads the answer. None of them adds a switcher.

| Seam | Where | A bilingual reader gets | A one-language reader gets |
|---|---|---|---|
| **Verse** | Bible tab, verse sheet (`VerseActionSheet`) | One extra tile named after their other language (for example "简体中文"). It shows the same verse from a licensed version, with its abbreviation and copyright. Compare interleaves ±2 verses, and "Side by side" opens ±5 verses (`VerseComparePane`, `ParallelPassageView`). | The same sheet without the language tile. Compare lists other licensed versions in their own language. |
| **Plan** | Plans tab, plan reader (`DailyReaderView`, `BilingualDevotionalCard`) | The bilingual pill (inline or side by side), remembered per member (`BilingualSettings.use(memberId:)`). | No pill. `BilingualSettings.active` returns nil whatever is saved. |
| **Profile** | You > Profile > Languages (`LanguageProfileForm`), Discover > Bibles (`BiblesInYourLanguagesView`) | A live "What this changes" list. Bibles shows which licensed versions exist in each of their languages, and says "No licensed version yet" for Malay. | "What this changes" says "No language buttons or tags anywhere". Bibles shows their one language, and the other-languages list stays collapsed. |
| **Group** | Home > Community, the Reflect tile, the verse chip (`GroupStore`, `CommentRowView`, `ReflectionVerseSheet`) | Reflect from a verse with a "Reflecting on Romans 8:28" chip. Others' reflections arrive translated, marked "Translated from 简体中文 · View original". | The same, with no translation line in a one-language group. |

The tab shell is the system `TabView`, with Home as the default tab (W2-1 integrates it; see the device checks in [EVIDENCE.md](EVIDENCE.md#device-checks)).

---

## Licensed first, and the study aid labelled

The aim is Scripture integrity. Valley shows Scripture only from a licensed version, with its abbreviation and copyright line, and never presents machine output as Scripture.

- **Licensed first.** `TranslateTarget.resolve` returns `.licensed(heart)` when the heart language has a licensed version through our app key. The tile is then named after that language, and the pane shows licensed text only. The versions in code are BSB (English), CSBS (简体中文) and IRVTam (Tamil). P1 checks that they are permitted (`[[RESULT: P1 coverage · device · network · date]]`).
- **The study aid, labelled.** Malay has no licensed version through our key, so the resolver returns `.studyAid`. The tile then says "Translate" rather than a language name. The pane opens with "No licensed Bahasa Melayu Bible is available yet. You're reading BSB." The licensed source verse sits on top. Beneath it, a dashed panel is labelled "Machine translation · study aid, not Scripture" and "Translated by machine from …". The panel has no Copy or Share, and its text cannot be selected (`StudyAidService`, `VerseTranslatePane`). The judges see where the line is drawn, rather than a guardrail held only by absence.
- **Visible states, never a frozen sheet.** Every load runs inside `withDeadline`: loading at once, "Still working…" after 4 s, then failed with "Try again" at 10 s total. A connectivity check chooses between "You're offline" and "Couldn't load this right now." The study aid uses one 10 s budget for the source text and the translation together.
- **The gap stated where it applies.** If a reader's primary language has no licensed Bible, the chapter header carries the same notice (`MalayChapterHeader`). Discover > Bibles shows the permitted count and up to five names per language, and "No licensed version yet" for Malay.
- **Copy and Share carry attribution.** Copy pastes the licensed text with "— label · ABBR". When the text has not loaded it copies the reference only ("Copied reference"). A verse image carries the licensed text, label · ABBR, the copyright and the image's attribution, or falls back to a plain Valley card. Machine text is never put on a verse image.
- **Compare never machine-translates.** If a language has only one licensed version, Compare shows ±2 verses of context and "This is the only licensed version Valley can show in …", so it is never a dead end.

What this does not prove: the quality of the study aid. The translator prompt was written for reflections, not Scripture. Native review is on the next-experiment list.

## Why one-language readers see nothing new

The brief says it plainly: "For one-language readers: multilingual features can add clutter", and its design constraint asks for an experience "just as clean for one-language readers".

- The language tile is `EmptyView()` when `TranslateTarget.resolve` returns `.none`.
- The plan pill appears only `if languages.profile.isMultilingual`.
- Plans rows show "7 days" without "· 4 languages", and the Plan languages row is hidden.
- Discover has no Languages tile. It was cut and replaced by "Today", because it duplicated the profile and showed a language entry to everyone.
- Group language tags follow the existing `isGroupMultilingual` rule.
- No "Other languages ▾" menu, and no trailing Translate tile for one-language readers.

H7 tests this: Sarah's screenshots of all five tabs and the verse sheet should show zero language affordances, counted by someone other than the screen's author ([EXPERIMENT.md](EXPERIMENT.md#h7)).

## Why insert-first for reflections

A reflection is a person speaking to their group. Making everyone wait on a laptop model before the words appear would turn the slowest part of the system into the experience.

- `GroupStore.sendsBeforeTranslating = true`. The reflection is inserted at once, so it appears for everyone. The translations are patched on afterwards and arrive through a realtime UPDATE.
- Until then readers see "Translation on its way" ("翻译稍后送达"). A repair schedule retries missing translations from start, refresh and resume, for about four minutes.
- The author's own words are never changed in front of them. Readers always see "Translated from … · View original", so they know a machine stood between them.
- Fallback: if insert-first fails at the gate, `sendsBeforeTranslating = false` keeps the deadline on the older translate-then-insert path.

## Why no flags

Flags stand for countries, not languages. 简体中文 is read in many countries, and Tamil and Malay readers in Singapore would not choose a flag for their own language. Valley names languages in their own script ("简体中文", "Bahasa Melayu", "தமிழ்") through `displayName`, and uses SF Symbols for actions.

## The paraphrase label on plan prose, and why we did not edit the content

The plan devotionals are the team's own text in four languages. Some paragraphs quote Scripture inside the prose (for example Day 3, Isaiah 43:1–3). Those quotes are the plan writer's rendering, not a licensed Bible.

- A devotional `.quote` segment that has a reference renders from the licensed Bible, with its abbreviation and copyright. Without a reference it carries "Unofficial rendering · not from a licensed Bible".
- A prose paragraph that contains a curly quotation mark (“ or 「) carries "Any Scripture quoted here is the plan writer's rendering, not from a licensed Bible." The wording stays true when the quote is of a person rather than Scripture. Quotes without curly marks can be missed, and [EVIDENCE.md](EVIDENCE.md#limits) says so.
- **Why we did not edit the content:** the Malay and Tamil seed text is unreviewed. Rewriting devotional text in four languages the day before the demo was riskier than labelling it honestly at render time.

## The personal library, and why it is framed this way

Highlights, saves, notes, prayers, a verse image, Listen, Discover search, a streak and badges make Valley a Bible app people would keep using, not only a demo seam. Each one is built to keep the honesty rule.

- **Highlights, saves and notes.** The colour row (orange, yellow, blue, then "More colours" and Remove) paints the verse and syncs across the member's phones. Saves toggle at once. Notes open in the sheet. You > Saved lists them with the licensed verse text, label · ABBR and copyright. Valley stores highlights in its own table and paints them locally, because SDK server highlights need YouVersion sign-in.
- **Writes never block.** `LibraryStore` writes are optimistic. If the tables are missing, the store falls back to a file on the phone and says "Saved on this phone only". A failed write says "Not synced yet" with Try again. Offline, it shows what is saved on the phone. A missing table or a dead network never crashes or freezes a screen.
- **Prayers are private by default.** A private prayer is never translated or sent anywhere but the member's own rows. A shared prayer appears in Community > Prayers at once, and is machine-translated only in a multi-language group, marked "Machine translation from …".
- **Listen says what it is.** The bar always says "Device voice · not a recorded Bible". With no voice for the language installed, it says so and stays disabled.
- **Discover search finds verses only**, in the reader's own Bible, with label · ABBR, licensed text and a copyright footer. A Malay reader searches BSB, with a notice.
- **The streak and badges are personal.** The rubric analysis warns that streaks and badges look hollow inside a family group. So they appear only on the You tab, for the member's own eyes. They are computed only from real activity dates on this phone's calendar: plan progress, highlights, saves, notes, prayers and reflections (`ActivitySummary.compute`). Nothing is seeded, and future-dated activity is ignored. They are never shown to the group, and nothing lists who has not read. Home shows presence ("who has read today"), never absence. When a load fails, the stat cards show "—", never a made-up 0. Whether even a personal streak feels like pressure is on the validate-next list.

## What we cut, and why

Copied from PLAN §3.

- **Home flip button and VOTD card.** `VotdImagesView` has a hard `if true`, and VOTD is not our seam.
- **Discover search over plans and topics.** Search covers verses only (F22). Topic and image results from `unified` are not shown, because they have no destination screen.
- **Community unread dot.** There is no read-state model.
- **Recorded audio Bible.** The SDK has none. Listen (F21) uses the device voice and says so.
- **SDK server highlights.** They need YouVersion sign-in. Valley stores highlights in its own table and paints them locally (2.11.4).
- **Activity feed chips beyond the library lists.** You > Saved shows Highlights, Notes, Saved and Prayers only, all from real rows.
- **Prayer reminders and notifications.** No scheduling the day before the demo.
- **"Other languages ▾" menu and a trailing Translate for one-language readers.** These break the clean rule.
- **The Discover "Languages" tile.** It duplicated You > Profile > Languages and showed a language entry to one-language readers. It is replaced by "Today".
- **Whole-chapter interleave in the sheet.** Too long for a sheet; side by side covers it.
- **`.usingNavigationStack(.none)`.** It breaks the reader toolbar.
- **Edge `kind` redeploy.** It is a backend change the day before the demo.
- **The Lab screen as a demo surface.** It moves to the README; ProbeView is DEBUG-only.
- **"Swipe up" hint.** Use it only if the tall detent holds real content; it does not.
- **One-phone shake as the main demo.** Backup only.
- **Editing seed plan text.** Inline quotes are labelled at render time instead (W1-3), because Valley's ms/ta seed text is unreviewed and editing content the day before is riskier than labelling it.

The cut order if time ran short, library features first: L1 verse image, L2 Listen, L3 the all-badges list, L4 Discover search, L5 group prayer translation, L6 the group prayers section. Then: 1 side by side, 2 Bibles in your languages, 3 the Reflect tile and verse chip, 4 the You activity list beyond the stat cards, 5 the Compare interleave, 6 insert-first, 7 ms/ta strings beyond the tab labels and the verse sheet. `[[RESULT: which cuts, if any, were taken before the demo]]`

These are never cut: the verse sheet states, study-aid labelling and its deadline, the Malay notice and zh-Hans chrome, the pill gate, the quote and paraphrase labels, the new icon, the evidence pack and probe run, and the local fallback, "Device voice" line and image attribution if those features ship.

## The YouVersion layout we borrowed

Valley follows the structure of the YouVersion app, because the judges and its users already know it: a five-tab shell, a verse action sheet with a colour row and a row of tiles, a plans list with My plans and Find plans, and Discover tiles. Valley borrows the structure only:

- **Our own name:** Valley.
- **Our own icon:** it replaces the SDK sample logo.
- **Our own assets:** Discover plan cards use SF Symbols and colour fields, not YouVersion artwork.
- **SF Symbols for every action:** for example `book.closed`, `translate`, `highlighter`, `bookmark` and `speaker.wave.2`.
- **No marks or artwork copied, and other people's work credited.** The "Meet Jesus" plan reuses the outline of The Chosen's YouVersion plan with credit in the app, and its devotional text is our own. The SDK sample code is credited in `NOTICE`.
