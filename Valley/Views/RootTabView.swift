import SwiftUI
import YouVersionPlatform

/// Main navigation. Plan / Read / Settings.
///
/// Integration points (E3): swap the placeholders below for
/// - `PlanDayView` (Kynaston) in the Plan tab
/// - `ReaderScreenView` (Jiawei) in the Read tab
struct RootTabView: View {
    enum Tab: Hashable { case plan, read, settings }

    @Environment(LanguageProfileStore.self) private var languageStore

    @State private var selectedTab: Tab = .plan
    @State private var readerNavigation = BibleReaderNavigation()
    @State private var showDemoSwitcher = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                PlanTabPlaceholder()
            }
            .tabItem { Label("Plan", systemImage: "calendar") }
            .tag(Tab.plan)

            NavigationStack {
                BibleReaderView.restoringLastPassage(readerNavigation: readerNavigation)
                    .usingNavigationStack(.justForReader)
            }
            .tabItem { Label("Read", systemImage: "book.closed.fill") }
            .tag(Tab.read)

            SettingsView(showDemoSwitcher: $showDemoSwitcher)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .onShake { showDemoSwitcher = true }
        .sheet(isPresented: $showDemoSwitcher) {
            DemoPersonaSheet(readerNavigation: readerNavigation) {
                selectedTab = .read
            }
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
                    reference: BibleReference(versionId: 3034, bookId: "ROM", chapter: 8, verseStart: 28, verseEnd: 30),
                    fontSize: 17
                )
                .listRowInsets(EdgeInsets())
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

#Preview {
    RootTabView()
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
}
