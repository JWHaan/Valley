# Valley

**Watch the demo: [youtu.be/yOhnSBFlQps](https://youtu.be/yOhnSBFlQps)**

[![Valley demo video](https://img.youtube.com/vi/yOhnSBFlQps/hqdefault.jpg)](https://youtu.be/yOhnSBFlQps)

Valley is the iOS app we built for the YouVersion BridgeWord hackathon. A lot of families and church
groups here read the Bible in different languages. Grandma reads in Chinese, the kids read in
English, and when everyone tries to go through a plan together, someone gets left out. Valley lets a
group read the same plan, each person in their own language, and still talk about it together.
Reflections get translated for everyone, so Ah Ma can write in Chinese and Sarah reads it in English.

It's built on the [YouVersion Platform SDK for Swift](https://github.com/youversion/platform-sdk-swift) (Apache-2.0).

## What you need

- **Xcode 27+** with the iOS 27 simulator runtime
- A **YouVersion Platform app key**. You can register at [platform.youversion.com](https://platform.youversion.com/),
  or ask the team for the shared Valley key.

> Heads up on Xcode 27: Apple replaced `Simulator.app` with **Device Hub**. It opens on its own
> when you run from Xcode. If you need to focus a booted device yourself, use
> `open "devices://device/open?id=<UDID>"`.

## Getting it running (about 2 minutes)

1. Clone the repo:

   ```bash
   git clone git@github.com:JWHaan/Valley.git
   cd Valley
   ```

2. Make your local app-key file. It's gitignored, so please never commit a real key:

   ```bash
   cp AppKey.sample.swift Valley/AppKey.swift
   ```

3. Open `Valley/AppKey.swift` and fill in:
   - `key`: the YouVersion app key (replace `PASTE_YOUR_APP_KEY_HERE`)
   - `supabaseURL` / `supabaseAnonKey`: the team Supabase project (anon key only, ask Kynaston)

   If you have an older `AppKey.swift`, copy the sample again. Old copies don't have the Supabase
   fields and you'll get `type 'ValleyAppKey' has no member 'supabaseURL'`.

4. Open `Valley.xcodeproj`. Xcode pulls the Swift packages the first time (`platform-sdk-swift`
   5.7.x and `supabase-swift` 2.x, pinned in `Package.resolved`).

5. Pick the **Valley** scheme and any iOS simulator, then hit `Cmd+R`.

If the build fails with `cannot find 'ValleyAppKey' in scope`, you skipped step 3.

### On your own iPhone (free Apple ID works)

1. Xcode → Settings → Accounts → `+` → sign in with your Apple ID.
2. Select the **Valley** target → Signing & Capabilities → Team: *Your Name (Personal Team)*.
   If Xcode says the bundle ID is taken, change it to something like `com.valley.app.<yourname>`.
   Just don't commit that change. Discard it in `project.pbxproj` before you commit.
3. Plug in the phone, trust the Mac, and turn on Developer Mode
   (Settings → Privacy & Security → Developer Mode, then reboot).
4. Choose the iPhone as the run destination and hit `Cmd+R`.
5. The first time only: on the phone, go to Settings → General → VPN & Device Management and trust
   your developer profile. The build stays installed for 7 days.

### Demo tricks

- **Shake the phone** (or triple-tap *Version* in Settings) to open a hidden demo sheet. From there
  you can switch between Sarah (English only), Wei (English + 中文) and Ah Ma (中文 only), replay
  onboarding, or open the original SDK sample screens. The Bible card in there is a quick way to
  check the app key works.
- In the simulator, shake is Device → Shake (`Ctrl+Cmd+Z`).

## How the project is laid out

```
Valley.xcodeproj/      Xcode project (open this)
Valley/                App source. Folder-synced, so new files just build
  ValleyApp.swift      App entry point, SDK setup, injects LanguageProfileStore
  AppKey.swift         (gitignored) app key + Supabase creds, see setup above
  Models/
    LanguageProfile.swift  AppLang, LanguageProfile, LanguageProfileStore (shared contract, Evan)
    DemoPersona.swift      Seeded persona + group UUIDs (match these in the Supabase seed SQL)
  Views/
    RootTabView.swift      Tab shell (Home / Bible / Plans / Discover / You), onboarding cover, demo sheet
    OnboardingView.swift   "Which languages do you live in?"
    SettingsView.swift     App settings and the version row (triple-tap opens the demo sheet)
    DemoPersonaSheet.swift Hidden persona switcher + shake detection
    Reader/                Verse action sheet, other-language pane, study aid, Compare, side by side
    Home/, Discover/, Plans/, You/  Tab screens (You > Profile > Languages is where languages change)
    Group/                 Community: "Start a group" sheet, group prayers, progress strip, verse sheet
    Library/               Highlights, saves, notes, prayers, Listen, streak
    Debug/ProbeView.swift  On-device probes (DEBUG only), see scripts/experiments/README.md
  Services/, Data/       (Jiawei / Kynaston) BibleService, SupabaseService, seed plan data
  NavigateView.swift   Example of driving the reader from code
  Votd*.swift          Verse of the Day views
  CardView.swift       Bible text in a card layout
  ProfileView.swift    YouVersion sign-in flow
  Localizable.xcstrings  SDK sample strings only. Valley's own UI strings live in Swift *Strings enums (en, zh-Hans, ms, ta)
  Assets.xcassets/     App icon (light, dark and tinted PNGs) and accent colour
AppKey.sample.swift    Template for the key file, copy it into Valley/
scripts/               make_app_icon.swift (draws the app icon), local-llm/ (translation tunnel), experiments/
```

**The app icon** is a sunrise over a valley: a red sun (our accent, `#DB3C48`) half up behind a sage
ridge, with a deep green ridge in front, on a cream sky. Dark mode gets a dark sky, and tinted mode
is grey on clear. It's drawn in code, so if you want to change it, edit `scripts/make_app_icon.swift`
and run this from the repo folder:

```bash
swift scripts/make_app_icon.swift Valley/Assets.xcassets/AppIcon.appiconset
```

That rewrites `ValleyIcon.png`, `ValleyIcon-dark.png` and `ValleyIcon-tinted.png` (1024 px each),
and you get the same output every time.

## About the SDK sample code

We started from the SDK's `Examples/SampleApp` (Apache-2.0), see `NOTICE`. The SDK itself comes in
as a versioned remote package. Please don't copy SDK sources into this repo. Bump the package
version instead.

## Building from the command line

```bash
xcodebuild -project Valley.xcodeproj -scheme Valley \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData build

# install + launch on a booted simulator
xcrun simctl install booted DerivedData/Build/Products/Debug-iphonesimulator/Valley.app
xcrun simctl launch booted com.valley.app
```

## Plans and groups (Kynaston, lanes B + D)

The **Plan** tab runs a 7-day plan ("I Have a New Name", in en / 简体中文 / ms / தமிழ்) with live
group check-ins and reflections that get translated automatically.

It works **offline straight away**, using an in-memory `LocalDemoBackend` with no translation. To
go live:

1. **Supabase project** → SQL Editor → run each file in `supabase/migrations/`, oldest first:
   - `20261128000000_bridgeword.sql`: tables, open demo RLS, Realtime, and the seed group
     "Tan Family Cell Group" with Sarah / Wei / Ah Ma
   - `20261128120000_multi_plan.sql`: progress and comments per plan
   - `20261128200000_personal_library.sql`: highlights, saved verses, notes and prayers
   - `20261129100000_groups_and_friends.sql`: one person in many groups, eight seeded friends
     and a second group (more in *Groups and friends* below)
2. **Edge Function** (needs the Supabase CLI):
   ```bash
   supabase functions deploy translate --no-verify-jwt
   ```
   Don't skip `--no-verify-jwt`. The app calls with the publishable key, which isn't a JWT, so with
   JWT checks on, every call comes back 401. If you deploy from the dashboard, turn **Verify JWT**
   off in the function's settings.
3. **The translation model is open source and needs no API key.** Reflections are translated by
   Gemma 4 (open weights) running in [Ollama](https://github.com/ollama/ollama) on one of our laptops.
   The Edge Function reaches it through a free Cloudflare quick tunnel, no Cloudflare account needed.
   On the laptop (Apple Silicon, 16 GB RAM is plenty):
   ```bash
   brew install ollama cloudflared deno
   scripts/local-llm/start.sh
   ```
   The first run creates a token in `~/.config/bridgeword/llm-token` and stops. Set that token as the
   `LOCAL_LLM_TOKEN` secret (Dashboard → Edge Functions → Secrets, or
   `supabase secrets set LOCAL_LLM_TOKEN=$(cat ~/.config/bridgeword/llm-token)`), then run the script
   again. It downloads the model (~9 GB, only once), starts Ollama, a token-checking proxy
   (`scripts/local-llm/proxy.ts`) and the tunnel, then tells the function the tunnel URL. That way a
   new tunnel URL never needs a dashboard edit. Keep it running, and keep the laptop awake and online,
   during the demo. The seeded comments already have their translations.
   There's an optional hosted fallback: `supabase secrets set OPENAI_API_KEY=sk-...`. It's only used
   if the laptop model is down, and `OPENAI_BASE_URL` can point it at any OpenAI-compatible API.
4. **Swift package**: I already added `supabase-swift` (product Supabase) to the project.
5. **Config**: put the project URL and publishable (anon) key in `Valley/AppKey.swift`
   (`supabaseURL`, `supabaseAnonKey`). The file is gitignored. Never put a secret or service-role
   key there.

While those are still placeholders, the console prints `using LocalDemoBackend`.

**Switching personas:** use the `DemoPersonaSheet` (shake the phone, or triple-tap the version row
in Settings). The seed UUIDs in the SQL match `DemoPersona.swift`.

| File | Owner | Notes |
|---|---|---|
| `Models/CanonicalPlan.swift`, `Data/SeedPlanData.swift` | Kynaston | plan + Supabase row models, fixed seed UUIDs |
| `Services/SupabaseService.swift`, `GroupStore.swift`, `TranslationService.swift` | Kynaston | backend protocol, live + offline, realtime |
| `Views/PlanDayView.swift`, `GroupFeedView.swift`, `CommentRowView.swift`, `PlanStrings.swift` | Kynaston | UI strings follow the *profile* language |
| `Views/Home/CommunityView.swift`, `Views/Group/NewGroupSheet.swift`, `GroupStrings.swift` | Evan | group switcher, "Start a group" |
| `Views/DiscoverPlansView.swift`, `Data/PlanLibraryData.swift` | Kynaston | plans in every language (PR #10) |
| `Views/Home/Home*Card.swift`, `HomeFlowLayout.swift` | Evan | the cards on Home → Today |

### More than one plan ("Meet Jesus", 30 days)

Plans → Find plans → Group plans shows everything in `PlanCatalog` (`Data/MeetJesusPlanData.swift`).
If you tap Start on a different plan, the app checks with you first, then switches the open group
to it. "Meet Jesus" borrows the outline (day titles and scripture) from The Chosen's YouVersion plan
[77730](https://www.bible.com/reading-plans/77730), credited in the app. The devotionals are our own
writing in en / 简体中文 / ms / தமிழ். Please don't paste The Chosen's devotional text in, it's
copyrighted. Progress and comments are kept per plan, so on a live Supabase project run
`supabase/migrations/20261128120000_multi_plan.sql` after the base migration.

### Groups and friends

Anyone can start a group. On Home → Community, tap the group name at the top to get a menu of your
groups with how many people are in each. **New group** opens `NewGroupSheet` (`Views/Group/`), where
you name the group, choose a plan to read together ("I Have a New Name", 7 days, or "Meet Jesus",
30 days) and invite friends. The new group opens right away. Every group has its own plan, so
switching groups takes you to that group's plan on today's day (all groups share the demo start
date in `GroupRhythm`).

Under the name you'll see how many people are in the group and a flag for each country
("5 people · 🇸🇬 🇲🇾 🇮🇳 🇵🇭"). VoiceOver reads out the country names instead of the flags. If the
group reads in more than one language, those are listed too. Everyone reads in their own language,
and reflections get translated for the whole group.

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

The Tan family (Sarah, Wei and Ah Ma) live in Singapore.

On a live project, `20261129100000_groups_and_friends.sql`:
- moves membership into `group_members`, so one person can be in many groups (`members.group_id`
  stays as their first group, for older builds)
- adds `members.country` and `groups.created_by`
- reads each group's people through the `group_roster` view
- seeds a second group, "Friends Across Borders" ("Meet Jesus"; Wei, Sarah, Aisyah, Priya and
  Joshua), so the switcher has somewhere to go

Offline (`LocalDemoBackend`), you start with just the Tan family group, and any group you start
only lasts until you quit the app.

### Home, Plans and You

- **Home → Today** shows your open group under today's reading:
  - **Reading together**: who's read today, with a check next to each person.
  - **Latest reflection**: the newest one, in your language, translated the same way as in Community.
  - **This week**: the seven plan days, with a check on each day you finished. Missed days stay blank.
  Tapping either of the first two takes you to Community.
- **Plans** puts your open group's plan at the top, with a progress bar and a Continue button.
  Underneath, **Also reading** lists your other groups, and a **Start a group** card opens
  `NewGroupSheet`.
- **You → Profile → Your groups** lists your groups. Tap one to open it in Community, or tap
  **New group** to start another.

### Plans in every language (Kynaston, PR #10)

In YouVersion, you only see plans published in your own language. In Valley's Plans → Find plans,
language chips (My languages, All languages, then each language) let you browse plans written in
any language. A plan in another language opens a preview first, with a switch that flips the title,
description and Day 1 between the original and the translation. **Read in …** opens the whole plan
translated (`TranslatedPlanView`). The library (`Data/PlanLibraryData.swift`) adds four 3-day plans,
each written in just one language (English, 简体中文, Bahasa Melayu, தமிழ்). We wrote them for this
demo, so the Chinese, Malay and Tamil still need checking by a native speaker. Apple's on-device
translator doesn't do Tamil, so a Tamil plan only translates while the laptop model behind the
`translate` function is up.

### Plan overview and step-by-step reader (`Valley/PlanReader/`)

Tap the plan title on the Plan tab. `PlanDetailView` (hero, progress, Start/Read Today, day list)
leads to `DailyReaderView` (Devotional → each Scripture passage → Talk It Over, with a floating
Prev / Complete / Next bar). The "Read this plan in" button at the top right (`PlanTranslateMenu`)
lists every language you can read that day in, marked Original or Translated, and switches the
whole day. Scripture comes from a licensed version wherever one exists. The button shows up if
you have two languages in your profile, or if the plan isn't written in your language, and the app
remembers your choice for each member across relaunches. A machine-translated day says
"Translated by machine from … · View original". Finishing a day checks you in for the group.
The schema is in `ReadingPlanModels.swift`: all text is `LocalizedText` keyed by BCP-47 tag, and
scripture is stored as references only, with the verse text fetched live through the SDK. The full
Days 1–3 content is in `meet-jesus-days-1-3.json`, and the other days are adapted from `PlanCatalog`.

## What's real and what isn't

Sarah, Wei and Ah Ma are made-up personas, not people we interviewed. If you're judging or joining
the team, these are worth a read:

- [docs/PITCH.md](docs/PITCH.md): the 3-minute two-phone demo script, six slides, the backup plan and the rubric map
- [docs/DESIGN_RATIONALE.md](docs/DESIGN_RATIONALE.md): same shell, four seams; licensed first; the labelled study aid; design and motion; elders and accessibility; the shared plan; what we cut and why
- [docs/EXPERIMENT.md](docs/EXPERIMENT.md): the question, hypotheses H1–H7 with thresholds we set beforehand, the method, and what to test next
- [docs/EVIDENCE.md](docs/EVIDENCE.md): probe results with N, device, network and date; what's simulated; limits; the venue feedback log

We've run task T1 once, as an overnight rehearsal (demo iPhone 15 on 5G, laptop on home Wi-Fi,
29 Nov 2026 around 07:26 SGT). Those are rehearsal numbers, not venue numbers, so T1 needs another
run on the venue network before the pitch. The raw output (`Documents/probes-*.json` on the phone,
`scripts/experiments/out/*.csv` on the laptop) is pasted in the EVIDENCE appendix. Anything we didn't
run says "not measured". To run the probes yourself, see `scripts/experiments/README.md`.

To be upfront about what's simulated or limited:
- the personas, the eight friends and the first two groups are seeded
- there are no accounts, so an invited friend joins the new group straight away, with no invite to accept
- the database rules, including the personal-library tables, are an open demo policy
- translation runs on a model hosted on a laptop, reached over a tunnel through the `translate` Edge Function
- reflections that quote Scripture get machine-translated like any other reflection
- there's no licensed Malay Bible yet (we fall back to the BSB and show a notice)
- the Malay and Tamil strings haven't been reviewed
- Listen uses the device's voice, not a recorded Bible

Never put keys, the Supabase project URL or the tunnel host in these docs. Write the tunnel as
`https://<tunnel>.trycloudflare.com`.
