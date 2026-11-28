//
//  ReaderScreenView.swift
//  BridgeWord
//
//  Owner: Jiawei (inline Peek: Kynaston)
//
//  Full-chapter reader in the user's primary language.
//
//  - One-language readers: the standard YouVersion reader (SDK BibleReaderView), completely
//    unchanged. We pass no verse-tap handler, so the SDK's own behaviour (its verse actions
//    drawer / sign-in prompt) is kept.
//  - Multilingual readers: InlinePeekReaderView. Tapping a verse opens a YouVersion-style
//    drawer (highlight colours, Copy, Share) with a "Peek in 简体中文" tile; Peek drops the
//    same verse in the heart language inline, right under the tapped verse, so the reader
//    never leaves their place.
//
//  Notes on SDK 5.7.0:
//  - There is no `.verseActions(_:)` modifier (PR #310 is not in this release).
//    `onVerseTap:` is the supported hook. To check a future version, type
//    `BibleReaderView(...).verseActions` in Xcode and see if it autocompletes.
//  - BibleReaderView draws the whole chapter in one text view and takes every tap, so nothing
//    can be placed between its verses. That's why inline Peek uses its own reader built from
//    the SDK's BibleTextView (see InlinePeekReaderView).
//

import SwiftUI
import YouVersionPlatform

struct ReaderScreenView: View {
    let initialRef: PassageRef

    @Environment(LanguageProfileStore.self) private var profileStore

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
        if let peekLanguage {
            InlinePeekReaderView(initialRef: initialRef, peekLanguage: peekLanguage)
                // Fresh reader when the persona / languages change.
                .id("\(profile.primary.rawValue)|\(peekLanguage.rawValue)")
        } else {
            standardReader
        }
    }

    /// One-language readers: the standard YouVersion reader, unchanged.
    private var standardReader: some View {
        BibleReaderView(
            reference: BibleService.bibleReference(initialRef, lang: profile.primary),
            // nil keeps the SDK's default tap behaviour. The SDK asserts that either a handler is
            // given or sign-in is enabled, so pass a no-op handler when sign-in is turned off.
            onVerseTap: YouVersionPlatformConfiguration.isSignInEnabled ? nil : { _ in },
            showsFullChapter: true
        )
        .usingNavigationStack(.shared)
        // The SDK captures onVerseTap once, when the reader's view model is created,
        // so rebuild the reader when the reading language changes.
        .id(profile.primary.rawValue)
    }
}
