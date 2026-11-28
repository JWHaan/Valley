import SwiftUI

/// The ONLY place in the app where languages can be changed.
struct SettingsView: View {
    @Environment(LanguageProfileStore.self) private var languageStore
    @Binding var showDemoSwitcher: Bool

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        let profile = languageStore.profile

        NavigationStack {
            List {
                Section {
                    Picker(selection: Binding(
                        get: { languageStore.profile.primary },
                        set: { languageStore.setPrimary($0) }
                    )) {
                        ForEach(AppLang.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    } label: {
                        Label("Reading language", systemImage: "book")
                    }

                    Picker(selection: Binding(
                        get: { languageStore.profile.effectiveHeart },
                        set: { languageStore.setHeart($0) }
                    )) {
                        Text("Just one language").tag(AppLang?.none)
                        ForEach(AppLang.allCases.filter { $0 != profile.primary }) { lang in
                            Text(lang.displayName).tag(AppLang?.some(lang))
                        }
                    } label: {
                        Label("Language I pray in", systemImage: "heart")
                    }
                } header: {
                    Text("Languages")
                } footer: {
                    if let heart = profile.effectiveHeart {
                        Text("Touch and hold any verse to peek at it in \(heart.displayName). Your place in the reader stays put.")
                    } else {
                        Text("Add a second language to peek at verses in the language you pray in.")
                    }
                }

                Section {
                    LabeledContent("Version", value: appVersion)
                        .contentShape(Rectangle())
                        // Hidden demo persona switcher: triple-tap the version row (or shake the phone anywhere).
                        .onTapGesture(count: 3) {
                            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                            showDemoSwitcher = true
                        }
                } footer: {
                    Text("Scripture provided by YouVersion.")
                }
            }
            .navigationTitle("Settings")
            .animation(.snappy, value: profile)
        }
    }
}

#Preview {
    SettingsView(showDemoSwitcher: .constant(false))
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
}
