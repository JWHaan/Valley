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
    RootTabView.swift      Plan / Read / Settings tabs, onboarding cover, demo sheet
    OnboardingView.swift   "Which languages do you live in?"
    SettingsView.swift     The only place languages can be changed
    DemoPersonaSheet.swift Hidden persona switcher + shake detection
  Services/, Data/       (Jiawei / Kynaston) BibleService, SupabaseService, seed plan data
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
