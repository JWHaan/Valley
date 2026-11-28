import SwiftUI
import YouVersionPlatform

/// Main navigation. Plan / Read / Settings.
///
/// Integration point (E3): swap `PlanTabPlaceholder` for Kynaston's `PlanDayView`.
struct RootTabView: View {
    enum Tab: Hashable { case plan, read, settings }

    @Environment(LanguageProfileStore.self) private var languageStore

    @State private var selectedTab: Tab = .plan
    @State private var showDemoSwitcher = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                PlanTabPlaceholder()
            }
            .tabItem { Label("Plan", systemImage: "calendar") }
            .tag(Tab.plan)

            NavigationStack {
                ReaderScreenView(initialRef: .demoPassage)
            }
            .tabItem { Label("Read", systemImage: "book.closed.fill") }
            .tag(Tab.read)

            SettingsView(showDemoSwitcher: $showDemoSwitcher)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .onShake { showDemoSwitcher = true }
        .sheet(isPresented: $showDemoSwitcher) {
            DemoPersonaSheet()
        }
        .fullScreenCover(isPresented: Binding(
            get: { !languageStore.hasCompletedOnboarding },
            set: { _ in }
        )) {
            OnboardingView()
        }
    }
}

/// Temporary until Kynaston's PlanDayView lands. Shows the active profile so the
/// persona switcher can be verified on device.
private struct PlanTabPlaceholder: View {
    @Environment(LanguageProfileStore.self) private var languageStore

    var body: some View {
        let profile = languageStore.profile
        List {
            Section("Today") {
                BibleCardView(
                    reference: BibleService.bibleReference(
                        PassageRef(bookId: "ROM", chapter: 8, verseStart: 28, verseEnd: 30),
                        lang: profile.primary
                    ),
                    fontSize: 17
                )
                // Rebuild when the reading language changes (persona switch).
                .id(profile.primary)
                .listRowInsets(EdgeInsets())

                NavigationLink("Read full chapter") {
                    ReaderScreenView(initialRef: .demoPassage)
                }
            }
            Section("Signed in as") {
                LabeledContent("Member", value: languageStore.currentPersona?.name ?? "Custom")
                LabeledContent("Reads in", value: profile.primary.displayName)
                if let heart = profile.effectiveHeart {
                    LabeledContent("Prays in", value: heart.displayName)
                }
            }
        }
        .navigationTitle("I Have a New Name")
    }
}

extension PassageRef {
    /// Romans 8:28, the demo passage for Day 1 of "I Have a New Name".
    static let demoPassage = PassageRef(bookId: "ROM", chapter: 8, verse: 28)
}

#Preview {
    RootTabView()
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
}
