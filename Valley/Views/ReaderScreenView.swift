//
//  ReaderScreenView.swift
//  Valley
//
//  Full-chapter reader in the user's primary language, built on the SDK's BibleReaderView.
//  One-language readers: tapping a verse opens Valley's verse action sheet (VerseActionSheet).
//  Multilingual readers (with a heart-language Bible): InlinePeekReaderView, where Peek drops
//  the heart-language verse in under the tapped verse; its "More" tile opens VerseActionSheet.
//  The reader stays mounted underneath, so its scroll position never moves.
//
//  Notes on SDK 5.7.0:
//  - There is no `.verseActions(_:)` modifier; `onVerseTap:` is the supported hook.
//  - The SDK captures `onVerseTap` once, when the reader's view model is created, so the
//    reader is rebuilt (`.id`) only when the primary language changes.
//  - The SDK draws no underline for a tapped verse when a handler is passed. The selection is
//    not marked in the reader: `BibleReaderNavigation.focusReference` dims the chapter, has no
//    public way to clear it when the sheet closes, and clearing it via `request(_:)` scrolls
//    the reader. The sheet's own title names the verse instead.
//

import SwiftUI
import UIKit
import YouVersionPlatform

struct ReaderScreenView: View {
    let initialRef: PassageRef

    @Environment(LanguageProfileStore.self) private var profileStore
    @Environment(AppRouter.self) private var router
    @Environment(LibraryStore.self) private var library

    /// The verse the action sheet is about. nil closes the sheet.
    @State private var selectedRef: PassageRef?
    @State private var showActions = false
    @State private var nav = BibleReaderNavigation()
    /// Chapter of the most recent tap. Outlives the sheet, so Listen keeps the chapter the
    /// reader is on after the sheet closes. Reset when the reader is rebuilt.
    @State private var lastTappedChapter: PassageRef?

    init(initialRef: PassageRef) {
        self.initialRef = initialRef
    }

    private var profile: LanguageProfile { profileStore.profile }

    /// Chapter for Listen. BibleReaderNavigation exposes only `pendingRequest` (what the host asked
    /// for, not what the reader shows), and the SDK keeps the shown chapter internal, so the best
    /// host-side signal is the chapter of the last tapped verse, else the chapter the reader opened on.
    private var chapterRef: PassageRef {
        (selectedRef ?? lastTappedChapter ?? initialRef).chapterOnly
    }

    /// Heart language we can actually show (Malay has no licensed Bible yet, so no Peek for it).
    private var peekLanguage: AppLang? {
        guard profile.isMultilingual,
              let heart = profile.heart,
              BibleService.hasNativeVersion(for: heart),
              // e.g. primary Malay (falls back to BSB) + heart English: same text twice, so no Peek.
              BibleService.versionId(for: heart) != BibleService.versionId(for: profile.primary) else { return nil }
        return heart
    }

    var body: some View {
        if let peekLanguage {
            InlinePeekReaderView(initialRef: initialRef, peekLanguage: peekLanguage)
                .id("\(profile.primary.rawValue)|\(peekLanguage.rawValue)")
                .onAppear { library.repaintHighlights() }
                .safeAreaInset(edge: .bottom) { ListenBar() }
                .onChange(of: profileStore.profile) { ListenController.shared.stop() }
                .onChange(of: router.dismissTransientSheets) { ListenController.shared.stop() }
        } else {
            standardReader
        }
    }

    @ViewBuilder private var standardReader: some View {
        let primary = profile.primary
        // The handler is always set and never branches on the profile: the SDK captures it once,
        // and it asserts `onVerseTap != nil || isSignInEnabled`.
        let reader = BibleReaderView(
            reference: BibleService.bibleReference(initialRef, lang: primary),
            onVerseTap: { ref in
                let tapped = PassageRef(ref)
                selectedRef = tapped
                lastTappedChapter = tapped.chapterOnly
                showActions = true
            },
            showsFullChapter: true,
            readerNavigation: nav
        )

        (BibleService.hasNativeVersion(for: primary)
            ? reader
            : reader.chapterHeader { descriptor in MalayChapterHeader(descriptor: descriptor, lang: primary) })
            .usingNavigationStack(.shared)
            // Keyed on the primary language only: a heart-language change must not rebuild the
            // reader. The Bible tab adds its own outer `.id(router.bibleEpoch)`.
            .id(primary.rawValue)
            .onAppear { library.repaintHighlights() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ListenButton(chapter: chapterRef, lang: primary)
                }
            }
            .safeAreaInset(edge: .bottom) { ListenBar() }
            .sheet(isPresented: $showActions, onDismiss: { selectedRef = nil }) {
                if let selectedRef {
                    VerseActionSheet(ref: selectedRef, onClose: { showActions = false })
                }
            }
            .onChange(of: selectedRef) { _, new in
                if new == nil { showActions = false }
            }
            .onChange(of: profileStore.profile) {
                // Persona switch or language change: close the sheet so stale data never shows.
                selectedRef = nil
                lastTappedChapter = nil
                ListenController.shared.stop()
            }
            .onChange(of: router.dismissTransientSheets) {
                showActions = false
                ListenController.shared.stop()
            }
    }
}

// MARK: - Malay notice (F4)

/// Chapter header shown only when the primary language has no licensed Bible (Malay today).
/// A child view with its own state, because the reader captures its inputs once.
private struct MalayChapterHeader: View {
    let descriptor: BibleChapterDescriptor
    let lang: AppLang

    /// Abbreviation of the version actually shown (BSB for Malay), "BSB" until loaded.
    @State private var abbr = "BSB"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(VerseActionStrings.t(.noLicensed, lang, lang.displayName, abbr), systemImage: "info.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "\(descriptor.bookName) \(descriptor.chapterLabel)")
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .accessibilityElement(children: .combine)
        .task(id: lang) {
            let start = lang
            let loaded: String? = await withDeadline(VerseTiming.deadline) {
                await BibleService.abbreviation(for: start)
            }
            if !Task.isCancelled, start == lang, let loaded, !loaded.isEmpty {
                abbr = loaded
            }
        }
    }
}

#Preview {
    NavigationStack {
        ReaderScreenView(initialRef: .demoPassage)
    }
    .environment(LanguageProfileStore())
    .environment(GroupStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
