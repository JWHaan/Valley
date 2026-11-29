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
| **Verse** | Bible tab: Inline Peek drawer (`InlinePeekReaderView`, `VerseActionDrawer`), then the verse sheet (`VerseActionSheet`) | A tap opens a small drawer.<br>• **"Peek in 简体中文"** shows the same verse from a licensed version in place, under the original, with its copyright line.<br>• **"All actions"** opens the full sheet, which has one extra tile named after their other language. That tile shows the licensed verse with its abbreviation and copyright.<br>• **Compare** interleaves ±2 verses.<br>• **"Side by side"** opens ±5 verses (`VerseComparePane`, `ParallelPassageView`). It currently renders as stacked blocks, not columns. | No drawer: the tap opens the full sheet directly, with no language tile. Compare lists other licensed versions in their own language. A reader whose second language has no licensed Bible (Malay) also gets the full sheet directly, with a "Translate" tile. |
| **Plan** | Plans tab, plan reader (`DailyReaderView`, `PlanTranslateMenu`) | A "Read this plan in" menu on each plan day, marking each language Original or Translated. It replaced the bilingual pill in `515f2c5`.<br>• Picking a language switches the whole day, with Scripture from the licensed version where there is one.<br>• The choice is remembered per member across relaunches (`ContentTranslator.setReadingChoice`, `69e3397`).<br>• A machine-translated day says "Translated by machine from Spanish · View original". | No button on a plan written in their language. On a plan written in another language, such as María's Spanish plan, the button does appear, because otherwise they could not read it (`DailyReaderView.showsTranslateButton`). |
| **Profile** | You > Profile > Languages (`LanguageProfileForm`), Discover > Bibles (`BiblesInYourLanguagesView`) | A live "What this changes" list. Bibles shows which licensed versions exist in each of their languages, and says "No licensed version yet" for Malay. | "What this changes" says "No language buttons or tags anywhere". Bibles shows their one language, and the other-languages list stays collapsed. |
| **Group** | Home > Community, the Reflect tile, the verse chip (`GroupStore`, `CommentRowView`, `ReflectionVerseSheet`) | Reflect from a verse with a "Reflecting on Romans 8:28" chip. Others' reflections arrive translated, marked "Translated from 简体中文 · View original". | The same, with no translation line in a one-language group. |

The tab shell is the system `TabView`, with Home as the default tab (W2-1 integrates it; see the device checks in [EVIDENCE.md](EVIDENCE.md#device-checks)).

---

## Licensed first, and the study aid labelled

The aim is Scripture integrity. Valley shows Scripture only from a licensed version, with its abbreviation and copyright line, and never presents machine output as Scripture.

- **Licensed first.** `TranslateTarget.resolve` returns `.licensed(heart)` when the heart language has a licensed version through our app key. The tile is then named after that language, and the pane shows licensed text only. The versions in code are BSB (English), CSBS (简体中文) and IRVTam (Tamil). P1 confirmed that all three are permitted in the overnight rehearsal run (iPhone 15, 5G, 29 Nov 2026; [EVIDENCE.md](EVIDENCE.md#results-by-probe)).
- **The study aid, labelled.** Malay has no licensed version through our key, so the resolver returns `.studyAid`. The tile then says "Translate" rather than a language name. The pane opens with "No licensed Bahasa Melayu Bible is available yet. You're reading BSB." The licensed source verse sits on top. Beneath it, a dashed panel is labelled "Machine translation · study aid, not Scripture" and "Translated by machine from …". The panel has no Copy or Share, and its text cannot be selected (`StudyAidService`, `VerseTranslatePane`). The judges see where the line is drawn, rather than a guardrail held only by absence.
- **Visible states, never a frozen sheet.** Every load runs inside `withDeadline`: loading at once, "Still working…" after 4 s, then failed with "Try again" at 10 s total. A connectivity check chooses between "You're offline" and "Couldn't load this right now." The study aid uses one 10 s budget for the source text and the translation together.
- **The gap stated where it applies.** If a reader's primary language has no licensed Bible, the chapter header carries the same notice (`MalayChapterHeader`). Discover > Bibles shows the permitted count and up to five names per language, and "No licensed version yet" for Malay.
- **Copy and Share carry attribution.** Copy pastes the licensed text with "— label · ABBR". When the text has not loaded it copies the reference only ("Copied reference"). A verse image carries the licensed text, label · ABBR, the copyright and the image's attribution, or falls back to a plain Valley card. Machine text is never put on a verse image.
- **Compare never machine-translates.** If a language has only one licensed version, Compare shows ±2 verses of context and "This is the only licensed version Valley can show in …", so it is never a dead end.

What this does not prove: the quality of the study aid. The translator prompt was written for reflections, not Scripture. Native review is on the next-experiment list.

### Why this is faithful

Scripture in Valley comes only from licensed Bibles, shown with their abbreviation and copyright line, and no machine output is ever presented as Scripture. Machine translation carries people's words (reflections, prayers, plan prose) and the Malay study aid, and each of those is marked as translated, with the original one tap away; three of those labels do not yet say "machine" ([Limits](EVIDENCE.md#limits)). Where no licensed Bible exists, as for Malay, Valley says so in plain words, and its study aid cannot be copied, shared or put on a verse image.

## Why one-language readers see nothing new

The brief says it plainly: "For one-language readers: multilingual features can add clutter", and its design constraint asks for an experience "just as clean for one-language readers".

- The language tile is `EmptyView()` when `TranslateTarget.resolve` returns `.none`.
- The plan language button (`PlanTranslateMenu`) appears only for multilingual readers, or on a plan that is not written in the reader's language (`showsTranslateButton`). That second case is the one place a one-language reader sees a language control, and it appears only because the plan would be unreadable without it.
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
- **Prayers are private by default.** A private prayer is never translated or sent anywhere but the member's own rows. A shared prayer appears in Community > Prayers at once, and is machine-translated only in a multi-language group. It is marked "Translated from … · View original", the same label as reflections; Ah Ma saw "译自 English · 查看原文" on the phone. That label does not say "machine", although plan days and the study aid do, and [EVIDENCE.md](EVIDENCE.md#limits) lists this. "Praying for you", a way to tell someone you prayed for their request, is a next step: it is not built, and it needs a new table.
- **Listen says what it is.** The bar always says "Device voice · not a recorded Bible". With no voice for the language installed, it says so and stays disabled.
- **Discover search finds verses only**, in the reader's own Bible, with label · ABBR, licensed text and a copyright footer. A Malay reader searches BSB, with a notice.
- **The streak and badges are personal.** The rubric analysis warns that streaks and badges look hollow inside a family group. So they appear only on the You tab, for the member's own eyes. They are computed only from real activity dates on this phone's calendar: plan progress, highlights, saves, notes, prayers and reflections (`ActivitySummary.compute`). Nothing is seeded, and future-dated activity is ignored. They are never shown to the group, and nothing lists who has not read.
  - **Home's Today card shows presence only** (`f668307`): the avatars of people who have read today, with "N read today" or "Be the first to read today". Before that commit it showed every member, greyed out if they had not read, with "N of M read today", so Ah Ma could see who was behind.
  - **Community's progress strip shows presence only too** (`5397ad2`, from the plans-community lane). When a load fails, the stat cards show "—", never a made-up 0. Whether even a personal streak feels like pressure is on the validate-next list.

## Design and motion choices (29 Nov overnight)

The overnight brief was to raise the UI and motion. The work stayed in native SwiftUI, in one shared file of tokens and helpers (`Valley/Views/Shell/ValleyMotion.swift`).

- **Why not Flutter, three.js or a WebView.** Flutter would mean rewriting a working SwiftUI app the night before the demo. three.js or a WebView would put Scripture in a web layer that does not follow Dynamic Type, VoiceOver and Reduce Motion the way native text does. Liquid Glass (iOS 26 only) was skipped as well, because there was no time to judge its rendering over Scripture safely.
- **Principles.**
  - Motion explains a change of state, such as a peek opening, a translation landing or a day completed. It never decorates.
  - Scripture text never moves, scales or blurs; it appears in place. The study-aid label is the panel's first line and never animates. On a comment, the "Translated from …" label fades in with the translation it describes and never animates away.
  - Springs have no bounce: `standard` 0.35 s, `quick` 0.25 s and `gentle` 0.45 s are critically damped, and `sheet` (0.32 s) is damped at 0.9.
  - The only bounce is `celebrate`, on day complete.
  - Exits are quicker than entrances (0.15 s ease-out). Pressed buttons scale to 0.97, and staggered entrances step by 0.05 s, capped at six items.
  - The one decorative gradient (`ValleyGlow`) sits behind Home's Today card only, never behind Scripture, and is hidden from VoiceOver.
- **Haptics follow the same state change as the visual.**
  - Selection: segments and chips.
  - A light impact: peek, drawer and send.
  - Success: day complete and copy.
  - None for highlight colours, scrolling or typing.
- **Reduce Motion.**
  - Every helper (`withValleyAnimation`, `.valleyAnimation`, `.valleyEntrance`, `.valleyReveal`, `.valleyRise`, `.valleyPress`) falls back to a plain 0.2 s fade, with no movement or scale.
  - The landing blur on a newly translated comment drops to zero.
  - The code-review step found that the faint accent ring on a landing comment still plays under Reduce Motion, as opacity only. It is not fixed.
  - Reduce Motion was not switched on and checked on the phone.
- **Legibility.**
  - Captions, copyright lines and other small text use `metaText`: #636161 in light mode, about 6.2:1 on white and 5.8:1 on the canvas, against about 3.4:1 for the system `.secondary` on white. These ratios are computed from the colour values, not measured on screen. Dark mode uses the system secondary label.
  - Dark-mode cards get a hairline edge (`cardStroke`, white at 8%), because shadows vanish there.
  - Many controls in the reader, the plan day and Home set a 44 pt minimum frame. This was read in the code, not audited screen by screen.
- **How the honesty labels are presented.** Each label sits next to the text it describes, as caption text in `metaText`, so it reads as a plain fact. Only the "View original" link takes the accent colour, and the study-aid panel adds an orange warning icon.
  - Licensed verses carry label · ABBR and the copyright line under the text.
  - The study aid sits in a dashed orange panel headed "Machine translation · study aid, not Scripture".
  - A machine-translated plan day shows "Translated by machine from Spanish · View original" under the title, and shows it while the translation is still pending.
  - Comments and prayers carry a "Translated from … · View original" footer that opens the original inline.
  - Where no licensed Bible exists, a plain notice says so before any text: "No licensed Bahasa Melayu Bible is available yet. You're reading BSB."

## Elders and accessibility: what is honoured, what is not

Ah Ma is an illustrative persona for an older reader who reads only Mandarin. Whether such a reader manages Valley unaided is an open question ([EXPERIMENT Q4](EXPERIMENT.md#validate-next)), and the venue plan for it is [V2 in EVIDENCE](EVIDENCE.md#venue-plans), not yet done.

- **Honoured in the build.**
  - A zh-Hans profile gets the app's own screens in 简体中文 (the Swift `*Strings` enums).
  - A one-language reader gets no peek drawer on the Bible tab: a tap opens the full verse sheet directly.
  - Text uses system text styles, so it follows Dynamic Type. The peek verse is serif `.body`.
  - Discover and You switch to a stacked layout at accessibility sizes, and 18 source files size spacing and icons with `@ScaledMetric`.
  - People's names are shown in their own script.
- **Not honoured, or only partly.**
  - The tab-bar labels (`RootTabView.swift:100`) and Home's segment labels (`HomeView.swift:28`) stop growing at xxLarge. The rest of each screen keeps scaling.
  - The plan cover title is a fixed 46 pt serif (`PlanDetailView.swift:189`), shrinking to fit rather than following Dynamic Type.
  - The verse image is rendered at `.large` on purpose (`VerseImageSheet.swift:289`), so the shared picture looks the same for everyone.
  - The SDK reader's "Search" and one error banner stay in English for a zh-Hans reader.
- **Not checked on the phone:** the larger accessibility text sizes, VoiceOver and Reduce Motion. No native speaker has reviewed the Malay and Tamil strings.

## The shared plan: an explored direction

María is an illustrative persona. "Amados para amar" ("Beloved to love") is a seven-day plan the team wrote in Spanish for the demo (`SharedPlanData`). It explores one question: can a plan written in one language be read by the whole group?

- **Each reader opens it in their own language.** A machine-translated day says "Translated by machine from Spanish · View original", and View original opens the Spanish.
- **Some translations take two hops.** The translator starts from English when a plan has English (`translationSource`). The shared plan's English is itself machine text from the Spanish, so in the saved translations Tamil and Malay came from English (keys `ta|en` and `ms|en`), which came from Spanish (`en|es`). The label still names Spanish, the language the plan was written in. [Limits](EVIDENCE.md#limits) records this.
- **Scripture is never part of the translation.** Each passage loads from the reader's licensed Bible. A Malay reader gets BSB, with the notice.
- **Names are settled after translation** (`c7f0a27`, `PlanNames`). The apostle "Juan" becomes 约翰, John, Yohanes or யோவான், and María stays as written.
- **The engine order.**
  1. Apple's on-device Translation, used only when the language pair is already downloaded on the phone.
  2. Otherwise the server.
  3. Otherwise the original text.
- **Speed and caching.** On a cold cache, Day 1 showed in Tamil about 35 s after picking தமிழ் (iPhone 15, 29 Nov 04:42 SGT, N = 1, [driver timings](EVIDENCE.md#overnight-timings-on-the-phone-driver-timings-not-probes)). Finished translations are cached, newest 2,000 kept, together with each member's reading choice, so after a relaunch the plan reopens translated (`69e3397`).

<a id="god-terms"></a>
## The word for God

The translator prompt uses demo defaults: 神 (with 祂) for Chinese, and Tuhan for Malay. They are defaults for the demo, not our decision for anyone's church. Which term a group uses belongs to that community ([EXPERIMENT Q9](EXPERIMENT.md#validate-next)), and a per-group setting is future work. No Tamil term is set, and the overnight output mixed கடவுள் and தேவன்.

## What building it taught us

- **No licensed Malay Bible meant a study aid, not machine Scripture.** Our key gives no licensed Malay version, so the app says so and offers a clearly labelled study aid that cannot be copied or shared.
- **The guards exist because we saw drift.** In overnight testing the small model slipped Hangul into Tamil, glossed words in English ("神（God）的爱（love）") and wrote "Juan" or 胡安 for the apostle John. So the translator re-asks up to three times on script drift, converts Traditional Chinese to Simplified, strips English glosses for Chinese and Tamil, and settles names with `PlanNames`.
- **One language choice per day beat a bilingual toggle.** The Bilingual pill could only switch between the languages a plan was written in, so it did nothing for a plan that exists only in Spanish. `PlanTranslateMenu` (`515f2c5`) replaced it with "Read this plan in", which lists every language the day can be read in, marked Original or Translated, and switches the whole day.
- **People's words go first.** A laptop model must never hold up a reflection, so reflections are inserted first and translated afterwards ([insert-first](#why-insert-first-for-reflections)).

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

The cut order if time ran short, library features first: L1 verse image, L2 Listen, L3 the all-badges list, L4 Discover search, L5 group prayer translation, L6 the group prayers section. Then: 1 side by side, 2 Bibles in your languages, 3 the Reflect tile and verse chip, 4 the You activity list beyond the stat cards, 5 the Compare interleave, 6 insert-first, 7 ms/ta strings beyond the tab labels and the verse sheet.

**As built, 29 Nov:** no item on this list was cut, and each has its view in the code. This was checked by reading the code, not on the device; what was seen on the phone is in the [device checks](EVIDENCE.md#device-checks). Two things changed shape instead:
- The bilingual pill was replaced by the plan translate menu (`515f2c5`).
- Side by side ships, but renders as stacked blocks.

These are never cut: the verse sheet states, study-aid labelling and its deadline, the Malay notice and zh-Hans chrome, the plan translate-button gate, the quote and paraphrase labels, the new icon, the evidence pack and probe run, and the local fallback, "Device voice" line and image attribution if those features ship.

## The YouVersion layout we borrowed

Valley follows the structure of the YouVersion app, because the judges and its users already know it: a five-tab shell, a verse action sheet with a colour row and a row of tiles, a plans list with My plans and Find plans, and Discover tiles. Valley borrows the structure only:

- **Our own name:** Valley.
- **Our own icon:** it replaces the SDK sample logo.
- **Our own assets:** Discover plan cards use SF Symbols and colour fields, not YouVersion artwork.
- **SF Symbols for every action:** for example `book.closed`, `translate`, `highlighter`, `bookmark` and `speaker.wave.2`.
- **No marks or artwork copied, and other people's work credited.** The "Meet Jesus" plan reuses the outline of The Chosen's YouVersion plan with credit in the app, and its devotional text is our own. The SDK sample code is credited in `NOTICE`.
