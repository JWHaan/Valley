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

3. Open `Valley/AppKey.swift` and paste the app key in place of `PASTE_YOUR_APP_KEY_HERE`.

4. Open `Valley.xcodeproj` in Xcode. The first open resolves the
   `platform-sdk-swift` Swift package automatically (version 5.7.x, pinned in
   `Package.resolved`).

5. Select the **Valley** scheme, pick any iOS simulator, press `Cmd+R`.

Building before step 3 fails with `cannot find 'ValleyAppKey' in scope` — that means
you skipped the key file.

## Project layout

```
Valley.xcodeproj/      Xcode project (open this)
Valley/                App source — folder-synced, drop files in and they build
  ValleyApp.swift      App entry point, SDK configuration, root TabView
  AppKey.swift         (gitignored) the real app key — create it per setup above
  NavigateView.swift   Examples: driving the reader programmatically
  Votd*.swift          Verse of the Day views
  CardView.swift       Bible text in a card layout
  ProfileView.swift    YouVersion sign-in flow
  Localizable.xcstrings  UI strings (en, de, es-MX, fr, ar)
AppKey.sample.swift    Template for the key file — copy it into Valley/
```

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

1. **Supabase project** → SQL Editor → run `supabase/migrations/20261128000000_bridgeword.sql`
   (tables, open demo RLS, Realtime, seed group "Tan Family Cell Group" + Sarah / Wei / Ah Ma).
2. **Edge Function** (needs the Supabase CLI):
   ```bash
   supabase functions deploy translate
   supabase secrets set OPENAI_API_KEY=sk-...
   ```
3. **Swift package**: Xcode → File → Add Package Dependencies →
   `https://github.com/supabase/supabase-swift.git` (Up to Next Major from 2.0.0) → product **Supabase**
   → target Valley. (Code is behind `#if canImport(Supabase)`, so it builds either way.)
4. **Config**: `cp SupabaseConfig.sample.plist Valley/SupabaseConfig.plist` and fill in the project URL +
   anon key (gitignored).

Console prints `using LocalDemoBackend` if step 3 or 4 is missing.

**Demo persona switcher:** triple-tap the plan title on the Plan tab (Sarah / Wei / Ah Ma).
Temporary until Evan's E2 lands.

| File | Owner | Notes |
|---|---|---|
| `Models/CanonicalPlan.swift`, `Data/SeedPlanData.swift` | Kynaston | plan + Supabase row models, fixed seed UUIDs |
| `Services/SupabaseService.swift`, `GroupStore.swift`, `TranslationService.swift` | Kynaston | backend protocol, live + offline, realtime |
| `Views/PlanDayView.swift`, `GroupFeedView.swift`, `CommentRowView.swift`, `PlanStrings.swift` | Kynaston | UI strings follow the *profile* language |
| `Models/LanguageProfile.swift` | Evan | contract stub, replace with E2 |
| `Services/BibleService.swift` | Jiawei | contract stub, every language = BSB 3034 until J1 |
