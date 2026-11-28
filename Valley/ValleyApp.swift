import SwiftUI
import YouVersionPlatform

@main
struct ValleyApp: App {

    @State private var languageStore = LanguageProfileStore()

    init() {
        // Secrets live in AppKey.swift, which is gitignored — see README.md.
        // Get a key at https://platform.youversion.com/
        YouVersionPlatformConfiguration.configure(
            appKey: ValleyAppKey.key,
            appName: String(localized: "app.name"),
            signInPromptMessage: String(localized: "app.sign_in_prompt")
        )
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(languageStore)
                // App chrome follows the reader's primary language (falls back to English
                // for any string without a translation in Localizable.xcstrings).
                .environment(\.locale, languageStore.profile.primary.locale)
        }
    }
}
