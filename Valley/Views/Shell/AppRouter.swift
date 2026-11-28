import SwiftUI

// Shared contract (PLAN 2.1). W0 owns this file; everyone else codes against it.

enum AppTab: Hashable { case home, bible, plans, discover, you }
enum HomeSegment: Hashable, CaseIterable { case today, community }
enum YouSegment: Hashable, CaseIterable { case activity, saved, profile }   // `saved` added by the library lane (2.11)
enum PlansChip: Hashable, CaseIterable { case mine, find }

@MainActor @Observable final class AppRouter {
    var tab: AppTab = .home
    var homeSegment: HomeSegment = .today
    var youSegment: YouSegment = .activity
    var plansChip: PlansChip = .mine
    /// Navigation stacks of the Home and Bible tabs (RootTabView binds them).
    var homePath = NavigationPath()
    var biblePath = NavigationPath()
    /// Bible tab position. Change only through openInBible(_:).
    private(set) var bibleRef: PassageRef = .demoPassage
    /// Bumped by openInBible; RootTabView puts `.id(router.bibleEpoch)` on the Bible tab's ReaderScreenView.
    private(set) var bibleEpoch: Int = 0
    /// Set by the verse sheet's Reflect action; consumed (set to nil) by CommunityView.
    var pendingReflection: ReflectionDraft?
    /// Persona switcher sheet (shake, or triple-tap on Version in Settings).
    var showDemoSwitcher = false
    /// Bumped before the persona switcher opens. Every view that presents a sheet or
    /// full-screen cover observes it and closes its presentation.
    private(set) var dismissTransientSheets: Int = 0
    /// HomeView sets group.currentDay from GroupRhythm once per launch.
    var didSyncDay = false

    init() {}

    /// Plain-ref navigation: rebuilds the Bible tab reader at `ref`. Does not use BibleReaderNavigation.request.
    func openInBible(_ ref: PassageRef) {
        bibleRef = ref
        bibleEpoch += 1
        biblePath = NavigationPath()
        tab = .bible
    }

    /// Verse sheet "Reflect": jump to Home > Community (root) with a draft that carries the ref.
    func startReflection(on ref: PassageRef) {
        pendingReflection = ReflectionDraft(ref: ref)
        homePath = NavigationPath()
        homeSegment = .community
        tab = .home
    }

    /// Shake handler. Closes transient sheets first, then opens the switcher
    /// (SwiftUI cannot present a second sheet over an open one).
    func requestPersonaSwitcher() {
        dismissTransientSheets += 1
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            self.showDemoSwitcher = true
        }
    }
}
