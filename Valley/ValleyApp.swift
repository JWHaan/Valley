import SwiftUI
import YouVersionPlatform

@main
struct ValleyApp: App {

    @State private var languageStore = LanguageProfileStore()
    /// Shared live state for the group's canonical plan (Plan tab + Group Talk).
    @State private var groupStore = GroupStore()
    /// Translates content written in any language (e.g. a shared Spanish plan) into the reader's.
    @State private var contentTranslator = ContentTranslator()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = AppAppearance.defaultValue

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
                // Hands the translator an on-device Apple Translation session (and shows iOS's
                // "download language" sheet the first time a language pair is needed).
                .contentTranslationHost()
                .environment(languageStore)
                .environment(groupStore)
                .environment(contentTranslator)
                // App chrome follows the reader's primary language (falls back to English
                // for any string without a translation in Localizable.xcstrings).
                .environment(\.locale, languageStore.profile.primary.locale)
                // Light / Dark / Match phone, chosen in Settings (light by default).
                .onAppear { appearance.apply() }
                .onChange(of: appearance) { _, new in new.apply() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Catch up on check-ins and comments missed while the phone was locked or backgrounded.
            if phase == .active {
                Task { await groupStore.appBecameActive() }
            }
            // Save finished translations now rather than in a moment: the app may not come back.
            if phase == .background {
                contentTranslator.saveNow()
            }
        }
    }
}
