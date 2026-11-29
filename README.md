# Valley

iOS app built on the [YouVersion Platform SDK for Swift](https://github.com/youversion/platform-sdk-swift) (Apache-2.0).

## Requirements

- **Xcode 27+** with the iOS 27 simulator runtime installed
- A **YouVersion Platform app key** — register at [platform.youversion.com](https://platform.youversion.com/) or get the shared Valley key from the team (check the team vault / ask in chat)

> **Xcode 27 note:** Apple replaced `Simulator.app` with **Device Hub**. It opens
> automatically when you run from Xcode, or focus a booted device manually with
> `open "devices://device/open?id=<UDID>"`.

## Setup (one time, ~2 minutes)

1. Clone the repo:

   ```bash
   git clone git@github.com:JWHaan/Valley.git
   cd Valley
   ```

2. Create your local app-key file (it is gitignored — never commit a real key):

   ```bash
   cp AppKey.sample.swift Valley/AppKey.swift
   ```

3. Open `Valley/AppKey.swift` and fill in:
   - `key`: the YouVersion app key (replaces `PASTE_YOUR_APP_KEY_HERE`)
   - `supabaseURL` / `supabaseAnonKey`: the team Supabase project (anon key only, ask Kynaston)

   Already had an `AppKey.swift` from before? Re-copy the sample. Older copies are
   missing the Supabase fields and fail with `type 'ValleyAppKey' has no member 'supabaseURL'`.

4. Open `Valley.xcodeproj` in Xcode. The first open resolves the Swift packages
   automatically (`platform-sdk-swift` 5.7.x and `supabase-swift` 2.x, pinned in
   `Package.resolved`).

5. Select the **Valley** scheme, pick any iOS simulator, press `Cmd+R`.

### Running on your own iPhone (free Apple ID, no paid account)

1. Xcode → Settings → Accounts → `+` → sign in with your Apple ID.
2. Select the **Valley** target → Signing & Capabilities → Team: *Your Name (Personal Team)*.
   If Xcode complains the bundle ID is taken, change it to something unique like
   `com.valley.app.<yourname>`. **Don't commit that change**: discard it in
   `project.pbxproj` before you commit.
3. Plug in the iPhone, trust the Mac, and enable Developer Mode
   (Settings → Privacy & Security → Developer Mode, then reboot).
4. Pick the iPhone as the run destination and press `Cmd+R`.
5. First launch only: on the iPhone go to Settings → General → VPN & Device Management →
   trust your developer profile. Builds stay installed for 7 days.

### Demo tools

- **Shake the phone** (or triple-tap *Version* in Settings) to open the hidden demo sheet:
  switch between Sarah (EN only), Wei (EN + 中文) and Ah Ma (中文 only), replay onboarding,
  or open the original SDK sample screens (the Bible card there is the app-key smoke test).
- In the simulator, shake is Device → Shake (`Ctrl+Cmd+Z`).

Building before step 3 fails with `cannot find 'ValleyAppKey' in scope` — that means
you skipped the key file.

## Project layout

```
Valley.xcodeproj/      Xcode project (open this)
Valley/                App source — folder-synced, drop files in and they build
  ValleyApp.swift      App entry point, SDK configuration, injects LanguageProfileStore
  AppKey.swift         (gitignored) app key + Supabase creds, create it per setup above
  Models/
    LanguageProfile.swift  AppLang, LanguageProfile, LanguageProfileStore (shared contract, Evan)
    DemoPersona.swift      Seeded persona + group UUIDs (match these in Supabase seed SQL)
  Views/
    RootTabView.swift      Tab shell (target: Home / Bible / Plans / Discover / You), onboarding cover, demo sheet
    OnboardingView.swift   "Which languages do you live in?"
    SettingsView.swift     App settings and the version row (triple-tap opens the demo sheet)
    DemoPersonaSheet.swift Hidden persona switcher + shake detection
    Reader/                Verse action sheet, other-language pane, study aid, Compare, side by side
    Home/, Discover/, Plans/, You/  Tab screens (You > Profile > Languages is where languages change)
    Group/                 Community pieces: "Start a group" sheet, group prayers, progress strip, verse sheet
    Library/               Highlights, saves, notes, prayers, Listen, streak
    Debug/ProbeView.swift  On-device probes (DEBUG only), see scripts/experiments/README.md
  Services/, Data/       (Jiawei / Kynaston) BibleService, SupabaseService, seed plan data
  NavigateView.swift   Examples: driving the reader programmatically
  Votd*.swift          Verse of the Day views
  CardView.swift       Bible text in a card layout
  ProfileView.swift    YouVersion sign-in flow
  Localizable.xcstrings  SDK sample strings only; Valley's own UI strings are Swift *Strings enums (en, zh-Hans, ms, ta)
  Assets.xcassets/     App icon (light, dark and tinted PNGs) and accent colour
AppKey.sample.swift    Template for the key file — copy it into Valley/
scripts/               make_app_icon.swift (draws the app icon), local-llm/ (translation tunnel), experiments/
```

**App icon.** Dawn over a valley: a red sun (the accent, `#DB3C48`) half risen behind a far sage
ridge, with a deep green ridge in front, on a cream sky (a dark sky in dark mode; grey on clear in
tinted mode). It is drawn in code, so to change it edit `scripts/make_app_icon.swift` and run, from
this folder:

```bash
swift scripts/make_app_icon.swift Valley/Assets.xcassets/AppIcon.appiconset
```

It rewrites `ValleyIcon.png`, `ValleyIcon-dark.png` and `ValleyIcon-tinted.png` (1024 px each); the
output is the same every run.

## Contributing upstream sample code

This project started from the SDK's `Examples/SampleApp` (Apache-2.0); see `NOTICE`.
The SDK itself is a versioned remote package dependency — do not vendor or copy SDK
sources into this repo; bump the package version instead.

## Command-line build/test loop

```bash
xcodebuild -project Valley.xcodeproj -scheme Valley \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData build

# install + launch on a booted simulator
xcrun simctl install booted DerivedData/Build/Products/Debug-iphonesimulator/Valley.app
xcrun simctl launch booted com.valley.app
```

## BridgeWord: Plans + Group (Kynaston, Lanes B + D)

The **Plan** tab runs a 7-day canonical plan ("I Have a New Name", en / 简体中文 / ms / தமிழ்)
with live group check-ins and auto-translated reflections.

It works **offline out of the box** (in-memory `LocalDemoBackend`, no translation). To go live:

1. **Supabase project** → SQL Editor → run each file in `supabase/migrations/`, oldest first:
   - `20261128000000_bridgeword.sql`: tables, open demo RLS, Realtime, seed group
     "Tan Family Cell Group" + Sarah / Wei / Ah Ma
   - `20261128120000_multi_plan.sql`: progress and comments kept per plan
   - `20261128200000_personal_library.sql`: highlights, saved verses, notes and prayers
   - `20261129100000_groups_and_friends.sql`: one person in many groups, eight seeded friends
     and a second group (see *Groups and friends* below)
2. **Edge Function** (needs the Supabase CLI):
   ```bash
   supabase functions deploy translate --no-verify-jwt
   ```
   `--no-verify-jwt` matters: the app calls with the publishable key, which isn't a JWT, so
   with JWT verification on every call 401s. Deploying from the dashboard instead? Turn
   **Verify JWT** off in the function's settings.
3. **Translation model, open source, no API key.** Reflections are translated by Gemma 4
   (open weights) running in [Ollama](https://github.com/ollama/ollama) on a team laptop. The
   Edge Function reaches it through a free Cloudflare quick tunnel (no Cloudflare account needed).
   On the laptop (Apple Silicon, 16 GB RAM is enough):
   ```bash
   brew install ollama cloudflared deno
   scripts/local-llm/start.sh
   ```
   On the first run, the script creates a token in `~/.config/bridgeword/llm-token` and stops. Set
   that token as the `LOCAL_LLM_TOKEN` secret (Dashboard → Edge Functions → Secrets, or
   `supabase secrets set LOCAL_LLM_TOKEN=$(cat ~/.config/bridgeword/llm-token)`), then run the
   script again. It downloads the model (~9 GB, once), starts Ollama, a token-checking proxy
   (`scripts/local-llm/proxy.ts`) and the tunnel, then registers the tunnel URL with the function,
   so a new tunnel URL never needs a dashboard edit. Keep it running, and the laptop awake and
   online, for the demo. Seeded comments already carry their translations.
   Optional hosted fallback: `supabase secrets set OPENAI_API_KEY=sk-...` (tried only if the
   laptop model is down; `OPENAI_BASE_URL` points it at any OpenAI-compatible API).
4. **Swift package**: already added to the project by Evan (`supabase-swift`, product Supabase).
5. **Config**: put the project URL + publishable (anon) key in `Valley/AppKey.swift`
   (`supabaseURL`, `supabaseAnonKey`; the file is gitignored). Never put a secret or
   service-role key there.

Console prints `using LocalDemoBackend` while those are still placeholders.

**Demo persona switcher:** Evan's `DemoPersonaSheet` (shake the phone, or triple-tap the version
row in Settings). Seed UUIDs in the SQL match `DemoPersona.swift`.

| File | Owner | Notes |
|---|---|---|
| `Models/CanonicalPlan.swift`, `Data/SeedPlanData.swift` | Kynaston | plan + Supabase row models, fixed seed UUIDs |
| `Services/SupabaseService.swift`, `GroupStore.swift`, `TranslationService.swift` | Kynaston | backend protocol, live + offline, realtime |
| `Views/PlanDayView.swift`, `GroupFeedView.swift`, `CommentRowView.swift`, `PlanStrings.swift` | Kynaston | UI strings follow the *profile* language |
| `Views/Home/CommunityView.swift`, `Views/Group/NewGroupSheet.swift`, `GroupStrings.swift` | Evan | group switcher, "Start a group" |
| `Views/DiscoverPlansView.swift`, `Data/PlanLibraryData.swift` | Kynaston | plans in every language (PR #10) |
| `Views/Home/Home*Card.swift`, `HomeFlowLayout.swift` | Evan | the cards on Home → Today |

### Multiple plans ("Meet Jesus", 30 days)

Plans → Find plans → Group plans lists the plans in `PlanCatalog` (`Data/MeetJesusPlanData.swift`).
Tapping Start on another plan asks first, then switches the open group to it.
"Meet Jesus" reuses the outline (day titles and scripture) of The Chosen's YouVersion plan
[77730](https://www.bible.com/reading-plans/77730) with credit in-app. The devotionals are our own
en / 简体中文 / ms / தமிழ் text; don't paste The Chosen's devotional text in (copyrighted).
Progress and comments are per plan: on a live Supabase project, run
`supabase/migrations/20261128120000_multi_plan.sql` after the base migration.

### Groups and friends (start a group, read a plan together)

Anyone can start a group. On Home → Community, the group name at the top is a menu. It lists your
groups with a head count, and **New group** opens `NewGroupSheet` (`Views/Group/`): name the group,
pick the plan to read together ("I Have a New Name", 7 days, or "Meet Jesus", 30 days) and invite
friends. The new group opens straight away. Each group keeps its own plan, so switching groups
opens that group's plan at today's day (every group shares the demo start date in `GroupRhythm`).

Under the name, the header shows the head count and a flag for each country in the group
("5 people · 🇸🇬 🇲🇾 🇮🇳 🇵🇭"). VoiceOver reads the country names instead of the flags. When the
members read in more than one language, the header lists those languages too. Everyone reads in
their own language, and reflections are translated for the whole group.

The friends you can invite are seeded, from seven countries:

| Friend | Country | Reads in |
|---|---|---|
| Aisyah | Malaysia | Bahasa Melayu |
| Priya | India | தமிழ் + English |
| Joshua | the Philippines | English |
| Li Na | China | 简体中文 |
| Kavitha | Sri Lanka | தமிழ் |
| Daniel | Malaysia | English + 简体中文 |
| Hannah | Australia | English |
| Nurul | Brunei | Bahasa Melayu + English |

The Tan family (Sarah, Wei, Ah Ma) are in Singapore.

On a live project, `20261129100000_groups_and_friends.sql` does the following:
- moves membership into `group_members`, so one person can be in many groups (`members.group_id`
  stays as the first group, for older builds)
- adds `members.country` and `groups.created_by`
- reads each group's people through the `group_roster` view
- seeds a second group, "Friends Across Borders" ("Meet Jesus"; Wei, Sarah, Aisyah, Priya and
  Joshua), so the switcher has somewhere to go

Offline (`LocalDemoBackend`) you start with the Tan family group only. Groups you start offline
last until the app quits.

### Home, Plans and You

- **Home → Today** shows the open group under today's reading:
  - **Reading together**: who has read today, with a check per person.
  - **Latest reflection**: the newest one, in your language, translated the same way as in Community.
  - **This week**: seven plan days, with a check on each day you finished. Missed days are left blank.
  Tapping either of the first two opens Community.
- **Plans** puts the open group's plan on top, with a progress bar and a Continue button. Below it,
  **Also reading** lists your other groups, and a **Start a group** card opens `NewGroupSheet`.
- **You → Profile → Your groups** lists your groups. Tapping one opens it in Community, and
  **New group** starts another.

### Plans in every language (Kynaston, PR #10)

In YouVersion, readers only see plans published in their own language. In Plans → Find plans,
language chips (My languages, All languages, then each language) let anyone browse plans written
in any language. A plan written in another language opens a preview first. A switch flips the
title, description and Day 1 between the original and the translation, and **Read in …** opens
the whole plan translated (`TranslatedPlanView`). The library (`Data/PlanLibraryData.swift`)
adds four 3-day plans, each written in one language only (English, 简体中文, Bahasa Melayu,
தமிழ்). They were written for this demo, so the Chinese, Malay and Tamil still need a native
speaker's review. Apple's on-device translator has no Tamil, so a Tamil plan translates only
while the `translate` function's laptop model is up.

### Plan overview + step-by-step reader (`Valley/PlanReader/`)

Tap the plan title on the Plan tab. `PlanDetailView` (hero, progress, Start/Read Today, day list) →
`DailyReaderView` (Devotional → each Scripture passage → Talk It Over, floating Prev / Complete / Next bar).
The "Read this plan in" button at the top right (`PlanTranslateMenu`) lists every language the day can be read in,
marked Original or Translated, and switches the whole day, with Scripture from the licensed version where there is one.
It appears for readers with two languages in their profile, or on a plan not written in the reader's language, and the
choice is remembered per member across relaunches. A machine-translated day says "Translated by machine from … · View original".
Finishing a day checks you in for the group. Schema: `ReadingPlanModels.swift` (all text is `LocalizedText`
keyed by BCP-47 tag; scripture is references only, with verse text fetched live via the SDK). Rich Days 1–3
content lives in `meet-jesus-days-1-3.json`; other days are adapted from `PlanCatalog`.

## Evidence and limits

Written for judges and teammates. Sarah, Wei and Ah Ma are illustrative personas, not research participants.

- [docs/PITCH.md](docs/PITCH.md): the 3-minute two-phone demo script, six slides, the backup plan and the rubric map
- [docs/DESIGN_RATIONALE.md](docs/DESIGN_RATIONALE.md): same shell, four seams; licensed first; the labelled study aid; design and motion; elders and accessibility; the shared plan; what we cut and why
- [docs/EXPERIMENT.md](docs/EXPERIMENT.md): the question, hypotheses H1–H7 with thresholds set in advance, method, and what to validate next
- [docs/EVIDENCE.md](docs/EVIDENCE.md): probe results with N, device, network and date; what is simulated; limits; the venue feedback log

Task T1 has run once, as an overnight rehearsal (demo iPhone 15 on 5G and the laptop on home Wi-Fi, 29 Nov 2026
around 07:26 SGT). Its numbers are rehearsal numbers, not venue numbers, and T1 must be re-run on the venue network
before the pitch. The raw output (`Documents/probes-*.json` on the phone, `scripts/experiments/out/*.csv` on the laptop)
is pasted in the EVIDENCE appendix. Anything that did not run reads "not measured". How to run the probes:
`scripts/experiments/README.md`.

In short, what is simulated or limited:
- the personas, the eight friends and the first two groups are seeded
- there are no accounts, so an invited friend joins a new group straight away; there is no invite to accept
- the database rules, including the personal-library tables, are an open demo policy
- translation runs on a laptop-hosted model reached over a tunnel through the `translate` Edge Function
- reflections that quote Scripture are machine-translated like any other reflection
- there is no licensed Malay Bible (BSB fallback, with a notice)
- the Malay and Tamil strings are unreviewed
- Listen uses the device voice, not a recorded Bible

Never put keys, the Supabase project URL or the tunnel host in these docs. Write the tunnel as
`https://<tunnel>.trycloudflare.com`.
