import SwiftUI

/// App settings, pushed from You (gear). Languages are edited in `LanguageProfileForm`, which this
/// screen and You > Profile both open; there is one form, so there is one place to change them.
struct SettingsView: View {
    @Environment(LanguageProfileStore.self) private var languageStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var showDemoSwitcher: Bool
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = AppAppearance.defaultValue

    init(showDemoSwitcher: Binding<Bool>) {
        self._showDemoSwitcher = showDemoSwitcher
    }

    private var lang: AppLang { languageStore.profile.primary }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    /// "English" or "English · 简体中文"; the second name only for a multilingual profile.
    private var languageSummary: String {
        let profile = languageStore.profile
        guard let heart = profile.effectiveHeart else { return profile.primary.displayName }
        return profile.primary.displayName + " · " + heart.displayName
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    LanguageProfileForm()
                } label: {
                    LabeledContent {
                        Text(languageSummary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    } label: {
                        Label(YouStrings.t(.languagesRow, lang), systemImage: "character.bubble")
                    }
                }
            }

            Section(AppAppearance.sectionTitle(lang)) {
                Picker(AppAppearance.sectionTitle(lang), selection: $appearance) {
                    ForEach(AppAppearance.allCases) { option in
                        Label(option.title(lang), systemImage: option.symbol).tag(option)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section {
                LabeledContent(YouStrings.t(.version, lang), value: appVersion)
                    .contentShape(Rectangle())
                    // Hidden demo persona switcher: triple-tap the version row (or shake the phone anywhere).
                    .onTapGesture(count: 3) {
                        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                        showDemoSwitcher = true
                    }
            } footer: {
                Text(YouStrings.t(.scriptureBy, lang))
            }
        }
        .navigationTitle(YouStrings.t(.settings, lang))
        .animation(reduceMotion ? nil : .snappy, value: languageStore.profile)
    }
}

#Preview {
    NavigationStack {
        SettingsView(showDemoSwitcher: .constant(false))
    }
    .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
}
