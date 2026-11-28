import SwiftUI

// PLAN 2.11.5 (W1-10). Pushed inside the verse sheet (.pray) with the verse, or presented from the
// Prayers list (inside a NavigationStack) with no verse. Private by default. Saving never waits on
// translation: LibraryStore translates a shared prayer for the group after it is stored.

struct PrayerComposerSheet: View {
    private let verseRef: PassageRef?
    private let onDone: () -> Void

    @Environment(LibraryStore.self) private var library
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @State private var draft = ""
    @State private var shareWithGroup = false
    @FocusState private var editorFocused: Bool
    @ScaledMetric(relativeTo: .body) private var editorMinHeight: CGFloat = 176

    static let maxLength = 2000

    init(verseRef: PassageRef?, onDone: @escaping () -> Void) {
        self.verseRef = verseRef
        self.onDone = onDone
    }

    private var profile: LanguageProfile { languages.profile }
    private var lang: AppLang { profile.primary }
    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isTooLong: Bool { trimmed.count > Self.maxLength }
    private var canSave: Bool { !trimmed.isEmpty && !isTooLong }
    private var currentMember: GroupMember? { group.member(languages.currentMemberId) }
    private var isMember: Bool { currentMember != nil }

    /// Languages this reader writes in, for tagging the prayer. Falls back to the local profile.
    private var memberLanguages: [AppLang] {
        if let spoken = currentMember?.languages, !spoken.isEmpty { return spoken }
        return [profile.primary] + [profile.effectiveHeart].compactMap { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let verseRef {
                    LicensedVerseHeader(ref: verseRef,
                                        versionId: BibleService.versionId(for: lang),
                                        lang: lang,
                                        heading: { LibraryActionStrings.t(.prayingWith, lang, $0) })
                }

                LibraryTextEditor(text: $draft,
                                  placeholder: LibraryActionStrings.t(.prayPlaceholder, lang),
                                  minHeight: editorMinHeight,
                                  focused: $editorFocused)

                if isTooLong {
                    Label(LibraryActionStrings.t(.prayerTooLong, lang), systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if isMember {
                    sharingSection
                }

                if library.syncState == .phoneOnly {
                    PhoneOnlyFootnote(lang: lang)
                }
            }
            .padding(ValleyTheme.margin)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(ValleyTheme.canvas)
        .navigationTitle(VerseActionStrings.t(.pray, lang))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .interactiveDismissDisabled(!trimmed.isEmpty)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(LibraryActionStrings.t(.cancel, lang)) { onDone() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(LibraryActionStrings.t(.savePrayer, lang)) { save() }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
            }
        }
        .onAppear { editorFocused = true }
        .onChange(of: isMember) { _, member in
            if !member { shareWithGroup = false }
        }
    }

    private var sharingSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $shareWithGroup) {
                Label(LibraryActionStrings.t(.shareWithGroup, lang), systemImage: "person.2")
            }
            .tint(ValleyTheme.accent)
            .frame(minHeight: 44)

            if let caption = sharingCaption {
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, ValleyTheme.margin)
        .padding(.vertical, 10)
        .background(ValleyTheme.card, in: RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius, style: .continuous))
    }

    /// Off: private. On in a multilingual group: say it will be machine-translated. On in a
    /// one-language group: nothing to explain.
    private var sharingCaption: String? {
        if !shareWithGroup { return LibraryActionStrings.t(.privateNote, lang) }
        return group.isGroupMultilingual ? LibraryActionStrings.t(.groupTranslated, lang) : nil
    }

    private func save() {
        guard canSave else { return }
        editorFocused = false
        let text = trimmed
        let written = TranslationService.detectLanguage(of: text, among: memberLanguages, fallback: profile.primary)
        library.addPrayer(text: text,
                          lang: written,
                          verseRef: verseRef,
                          visibility: shareWithGroup && isMember ? .group : .private,
                          groupLanguages: group.groupLanguages)
        onDone()
    }
}

#Preview("With verse") {
    NavigationStack {
        PrayerComposerSheet(verseRef: .demoPassage, onDone: {})
    }
    .environment(LibraryStore())
    .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    .environment(GroupStore())
}
