import SwiftUI
import YouVersionPlatform

/// Main navigation: Home / Bible / Plans / Discover / You, the shell readers already know.
///
/// The group store and the personal library start here, at the root, so every tab sees live data
/// without the reader having to open Plans first. The router lives here too and is injected
/// outermost, so the persona sheet, the onboarding cover and every tab share one instance.
struct RootTabView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(\.scenePhase) private var scenePhase

    @State private var router = AppRouter()      // default tab is .home
    @State private var library = LibraryStore()

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        @Bindable var router = router

        TabView(selection: $router.tab) {
            Tab(value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    HomeView()
                }
            } label: {
                tabLabel(.tabHome, systemImage: "house")
            }

            Tab(value: AppTab.bible) {
                NavigationStack(path: $router.biblePath) {
                    ReaderScreenView(initialRef: router.bibleRef)
                        .id(router.bibleEpoch)
                }
            } label: {
                tabLabel(.tabBible, systemImage: "book.closed")
            }

            Tab(value: AppTab.plans) {
                NavigationStack {
                    PlansTabView()
                }
            } label: {
                tabLabel(.tabPlans, systemImage: "checkmark.rectangle.stack")
            }

            Tab(value: AppTab.discover) {
                NavigationStack {
                    DiscoverView()
                }
            } label: {
                tabLabel(.tabDiscover, systemImage: "magnifyingglass")
            }

            Tab(value: AppTab.you) {
                NavigationStack {
                    YouView()
                }
            } label: {
                tabLabel(.tabYou, systemImage: "person.crop.circle")
            }
        }
        .tint(.primary)
        .modifier(MinimizeTabBarOnScroll())
        .onShake { router.requestPersonaSwitcher() }
        .sheet(isPresented: $router.showDemoSwitcher) {
            DemoPersonaSheet()
        }
        .fullScreenCover(isPresented: Binding(
            get: { !languages.hasCompletedOnboarding },
            set: { _ in }
        )) {
            OnboardingView()
        }
        .task {
            _ = Connectivity.shared
            await group.start(currentMemberId: languages.currentMemberId)
        }
        // Re-run when another group opens: group prayers belong to the open group.
        .task(id: group.groupId) {
            await library.start(memberId: languages.currentMemberId, groupId: group.groupId)
        }
        .onChange(of: languages.currentMemberId) { _, newId in
            group.setCurrentMember(newId)
            library.setCurrentMember(newId)
        }
        .onChange(of: scenePhase) { _, phase in
            // ValleyApp already calls group.appBecameActive(); this is the library's equivalent.
            if phase == .active {
                Task { await library.refresh() }
            }
        }
        // Outermost, so the persona sheet, the onboarding cover and every tab inherit both.
        .environment(router)
        .environment(library)
    }

    private func tabLabel(_ key: ShellStrings.Key, systemImage: String) -> some View {
        Label(ShellStrings.t(key, lang), systemImage: systemImage)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// iOS 26 lets the tab bar shrink while the reader scrolls; on iOS 18 this is a no-op.
private struct MinimizeTabBarOnScroll: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

extension PassageRef {
    /// Romans 8:28, the demo passage for Day 1 of "I Have a New Name".
    static let demoPassage = PassageRef(bookId: "ROM", chapter: 8, verse: 28)
}

#Preview {
    RootTabView()
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
        .environment(GroupStore())
        .environment(LibraryStore())
        .environment(ContentTranslator())
}
