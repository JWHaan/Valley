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
