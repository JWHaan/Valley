import SwiftUI
import YouVersionPlatform

@main
struct ValleyApp: App {

    @State private var selectedTab = 10
    @State private var readerNavigation = BibleReaderNavigation()
    // BridgeWord shared state (Evan: move into RootTabView during E3).
    @State private var languageStore = LanguageProfileStore()
    @State private var groupStore = GroupStore()

    init() {
        // The app key lives in AppKey.swift, which is gitignored — see README.md.
        // Get a key at https://platform.youversion.com/
        YouVersionPlatformConfiguration.configure(
            appKey: ValleyAppKey.key,
            appName: String(localized: "app.name"),
            signInPromptMessage: String(localized: "app.sign_in_prompt")
        )
    }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $selectedTab) {
                // BridgeWord: canonical plan + live group (Kynaston, Lanes B + D).
                NavigationStack {
                    PlanDayView()
                }
                .tabItem {
                    Label(PlanStrings.t(.planTab, languageStore.profile.primary), systemImage: "checklist")
                }
                .tag(10)

                NavigationStack {
                    BibleReaderView.restoringLastPassage(readerNavigation: readerNavigation)
                        .usingNavigationStack(.justForReader)
                }
                .tabItem {
                    Label("tab.bible", systemImage: "book.closed.fill")
                }
                .tag(0)

                NavigateView(navigation: readerNavigation, onNavigate: { selectedTab = 0 })
                    .tabItem {
                        Label("tab.navigate", systemImage: "arrow.uturn.right")
                    }
                    .tag(1)

                VotdContainerView()
                    .tabItem {
                        Label("tab.votd", systemImage: "sun.max.fill")
                    }
                    .tag(2)

                CardView()
                    .tabItem {
                        Label("tab.card", systemImage: "doc.plaintext")
                    }
                    .tag(3)

                ProfileView()
                    .tabItem {
                        Label("tab.profile", systemImage: "person.fill")
                    }
                    .tag(4)
            }
            .environment(languageStore)
            .environment(groupStore)
        }
    }
}
