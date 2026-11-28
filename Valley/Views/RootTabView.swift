import SwiftUI
import YouVersionPlatform

/// Main navigation. Plan / Read / Settings.
///
/// Plan tab = Kynaston's PlanDayView (live group + Group Talk).
struct RootTabView: View {
    enum Tab: Hashable { case plan, read, settings }

    @Environment(LanguageProfileStore.self) private var languageStore

    @State private var selectedTab: Tab = .plan
    @State private var showDemoSwitcher = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                PlanDayView()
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

extension PassageRef {
    /// Romans 8:28, the demo passage for Day 1 of "I Have a New Name".
    static let demoPassage = PassageRef(bookId: "ROM", chapter: 8, verse: 28)
}

#Preview {
    RootTabView()
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
        .environment(GroupStore())
        .environment(ContentTranslator())
}
