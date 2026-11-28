//
//  ReaderScreenView.swift
//  BridgeWord
//
//  Owner: Jiawei
//
//  Full-chapter reader in the user's primary language, built on the SDK's
//  BibleReaderView.
//
//  - One-language readers: a completely standard reader. We pass no verse-tap
//    handler, so the SDK's own behaviour (verse actions / sign-in prompt) is kept.
//  - Multilingual readers: tapping a verse opens PeekSheetView (the same verse in
//    the heart language) as a native medium-height sheet. The reader stays mounted
//    underneath, so its scroll position never moves; swipe down to return.
//
//  Notes on SDK 5.7.0:
//  - There is no `.verseActions(_:)` modifier (PR #310 is not in this release).
//    `onVerseTap:` is the supported hook. To check a future version, type
//    `BibleReaderView(...).verseActions` in Xcode and see if it autocompletes.
//  - We tried a floating "Peek in 简体中文" pill over the reader, but the reader's
//    text view takes taps even through SwiftUI overlays, so the pill was unreliable.
//    Tap-to-peek is direct instead.
//

import SwiftUI
import UIKit
import YouVersionPlatform

struct ReaderScreenView: View {
    let initialRef: PassageRef

    @Environment(LanguageProfileStore.self) private var profileStore

    /// Non-nil while the Peek sheet is open.
    @State private var peekedRef: PassageRef?

    init(initialRef: PassageRef) {
        self.initialRef = initialRef
    }

    private var profile: LanguageProfile { profileStore.profile }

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
        BibleReaderView(
            reference: BibleService.bibleReference(initialRef, lang: profile.primary),
            onVerseTap: verseTapHandler,
            showsFullChapter: true
        )
        .usingNavigationStack(.shared)
        // The SDK captures onVerseTap once, when the reader's view model is created.
        // So rebuild the reader when the primary language OR Peek availability changes
        // (e.g. demo persona switch Sarah -> Wei, both with English as primary).
        .id("\(profile.primary.rawValue)|\(peekLanguage?.rawValue ?? "none")")
        .sheet(item: $peekedRef) { ref in
            PeekSheetView(ref: ref)
        }
        .onChange(of: peekLanguage) { _, newValue in
            if newValue == nil { peekedRef = nil }
        }
    }

    /// nil keeps the SDK's default tap behaviour for one-language readers.
    /// The SDK asserts that either a handler is given or sign-in is enabled, so
    /// we pass a no-op handler when sign-in is turned off.
    private var verseTapHandler: ((BibleReference) -> Void)? {
        if peekLanguage != nil {
            return { reference in peekedRef = PassageRef(reference) }
        }
        return YouVersionPlatformConfiguration.isSignInEnabled ? nil : { _ in }
    }
}
