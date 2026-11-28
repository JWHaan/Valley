import SwiftUI
import YouVersionPlatform   // BibleTextLoadingPhase for VersePlaceholder

// PLAN 2.11.5 (W1-10). Pushed inside the verse sheet (.note) and presented from NotesListView.
// Works in either place as long as it sits inside a NavigationStack (its buttons live in the toolbar).
// Also holds the licensed-verse loader and header shared by the prayer composer and image sheet.

struct NoteEditorSheet: View {
    private let ref: PassageRef
    private let versionId: Int
    private let noteId: UUID?
    private let onDone: () -> Void

    @Environment(LibraryStore.self) private var library
    @Environment(LanguageProfileStore.self) private var languages
    @State private var draft = ""
    @State private var seeded = false
    @State private var confirmingDelete = false
    @FocusState private var editorFocused: Bool
    /// About eight lines of body text; grows with Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var editorMinHeight: CGFloat = 176

    static let maxLength = 4000

    init(ref: PassageRef, versionId: Int, noteId: UUID? = nil, onDone: @escaping () -> Void) {
        self.ref = ref
        self.versionId = versionId
        self.noteId = noteId
        self.onDone = onDone
    }

    private var lang: AppLang { languages.profile.primary }
    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isTooLong: Bool { trimmed.count > Self.maxLength }
    private var canSave: Bool { !trimmed.isEmpty && !isTooLong }
    private var existingNote: NoteRow? {
        guard let noteId else { return nil }
        return library.notes.first { $0.id == noteId }
    }
    private var hasChanges: Bool { trimmed != (existingNote?.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LicensedVerseHeader(ref: ref, versionId: versionId, lang: lang)

                LibraryTextEditor(text: $draft,
                                  placeholder: LibraryActionStrings.t(.notePlaceholder, lang),
                                  minHeight: editorMinHeight,
                                  focused: $editorFocused)

                if isTooLong {
                    Label(LibraryActionStrings.t(.noteTooLong, lang), systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if library.syncState == .phoneOnly {
                    PhoneOnlyFootnote(lang: lang)
                }

                if noteId != nil {
                    Button(role: .destructive) {
                        confirmingDelete = true
                    } label: {
                        Label(LibraryActionStrings.t(.deleteNote, lang), systemImage: "trash")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .padding(.top, 8)
                }
            }
            .padding(ValleyTheme.margin)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(ValleyTheme.canvas)
        .navigationTitle(VerseActionStrings.t(.note, lang))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .interactiveDismissDisabled(hasChanges)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(LibraryActionStrings.t(.cancel, lang)) { onDone() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(LibraryActionStrings.t(.saveNote, lang)) { save() }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
            }
        }
        .confirmationDialog(LibraryActionStrings.t(.confirmDelete, lang),
                            isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button(LibraryActionStrings.t(.deleteNote, lang), role: .destructive) { delete() }
            Button(LibraryActionStrings.t(.cancel, lang), role: .cancel) {}
        }
        .onAppear {
            seedIfNeeded()
            if noteId == nil { editorFocused = true }
        }
        .onChange(of: library.notes) { _, _ in seedIfNeeded() }
    }

    /// Fills the editor once with the stored note. If the library is still loading, it fills in when
    /// the note arrives, unless the reader has already started typing.
    private func seedIfNeeded() {
        guard !seeded else { return }
        guard noteId != nil else { seeded = true; return }
        guard let existingNote else { return }
        if draft.isEmpty { draft = existingNote.body }
        seeded = true
    }

    private func save() {
        guard canSave else { return }
        editorFocused = false
        library.saveNote(id: noteId, ref: ref, versionId: versionId, body: trimmed)
        onDone()
    }

    private func delete() {
        guard let noteId else { return }
        editorFocused = false
        library.deleteNote(noteId)
        onDone()
    }
}

// MARK: - Licensed verse (shared by note, prayer and image)

/// Licensed Scripture plus everything it must be shown with.
struct LicensedVerse: Equatable, Sendable {
    let text: String
    let label: String          // "Romans 8:28", in the version's language
    let abbreviation: String   // "BSB"
    let copyright: String      // first line of the version's copyright

    /// "Romans 8:28 · BSB".
    var attribution: String { "\(label) · \(abbreviation)" }
}

enum LicensedVerseLoad: Equatable, Sendable {
    case loading
    case loaded(LicensedVerse)
    case failed
    case notPermitted
}

enum LicensedVerseLoader {
    /// Text from VerseText (already deadline-bounded) and the label, abbreviation and copyright in
    /// parallel, each inside withDeadline. Text is only returned with its abbreviation and copyright.
    @MainActor static func load(_ ref: PassageRef, versionId: Int) async -> LicensedVerseLoad {
        let textLang = language(forVersion: versionId)
        async let outcome = VerseText.plain(ref, versionId: versionId)
        async let label = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.localizedLabel(for: ref, lang: textLang)
        }
        async let abbreviation = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: textLang)
        }
        async let copyright = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.copyrightCaption(for: textLang)
        }
        let (text, loadedLabel, loadedAbbreviation, loadedCopyright) = await (outcome, label, abbreviation, copyright)

        switch text {
        case .notPermitted:
            return .notPermitted
        case .unavailable, .timedOut:
            return .failed
        case .text(let verseText):
            guard let abbr = loadedAbbreviation ?? knownAbbreviation(versionId),
                  let loadedCopyright, !loadedCopyright.isEmpty else { return .failed }
            // localizedLabel falls back to the raw USFM label ("ROM 8:28") on failure; treat that as missing.
            var resolvedLabel = ref.label(in: textLang)
            if let l = loadedLabel, !l.isEmpty, l != ref.usfmLabel { resolvedLabel = l }
            return .loaded(LicensedVerse(text: verseText,
                                         label: resolvedLabel,
                                         abbreviation: abbr,
                                         copyright: loadedCopyright))
        }
    }

    /// The app language whose Bible this version is (Malay has none of its own, so BSB maps to English).
    static func language(forVersion versionId: Int) -> AppLang {
        AppLang.allCases.first { BibleService.versionId(for: $0) == versionId } ?? .en
    }

    /// Abbreviations of the versions Valley reads, for when version metadata has not loaded.
    static func knownAbbreviation(_ versionId: Int) -> String? {
        switch versionId {
        case 3034: "BSB"
        case 43: "CSBS"
        case 1899: "IRVTam"
        default: nil
        }
    }
}

/// Card at the top of the note editor and prayer composer: "Romans 8:28 · BSB", the verse, its copyright.
/// While loading or after a failure it shows the reference and a VersePlaceholder with Try again;
/// the editor below stays usable either way.
struct LicensedVerseHeader: View {
    private let ref: PassageRef
    private let versionId: Int
    private let lang: AppLang
    private let heading: (String) -> String

    @State private var load: LicensedVerseLoad = .loading
    @State private var reload = 0

    /// `heading` turns "Romans 8:28 · BSB" into the line shown above the verse (e.g. "Praying with …").
    init(ref: PassageRef, versionId: Int, lang: AppLang, heading: @escaping (String) -> String = { $0 }) {
        self.ref = ref
        self.versionId = versionId
        self.lang = lang
        self.heading = heading
    }

    private var textLang: AppLang { LicensedVerseLoader.language(forVersion: versionId) }
    private var fallbackAttribution: String {
        let label = ref.label(in: textLang)
        guard let abbr = LicensedVerseLoader.knownAbbreviation(versionId) else { return label }
        return "\(label) · \(abbr)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch load {
            case .loaded(let verse):
                Text(heading(verse.attribution))
                    .font(.subheadline.weight(.semibold))
                Text(verse.text)
                    .font(.body)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verse.copyright)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .loading:
                referenceLine
                VersePlaceholder(phase: .loading, versionLabel: versionLabel, lang: lang, onRetry: retry)
            case .failed:
                referenceLine
                VersePlaceholder(phase: .failed, versionLabel: versionLabel, lang: lang, onRetry: retry)
            case .notPermitted:
                referenceLine
                VersePlaceholder(phase: .notPermitted, versionLabel: versionLabel, lang: lang, onRetry: retry)
            }
        }
        .padding(ValleyTheme.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .valleyCard()
        .accessibilityElement(children: .contain)
        .task(id: "\(ref.id)|\(versionId)|\(reload)") {
            let startRef = ref
            load = .loading
            let result = await LicensedVerseLoader.load(ref, versionId: versionId)
            guard !Task.isCancelled, startRef == ref else { return }
            load = result
        }
    }

    private var versionLabel: String { LicensedVerseLoader.knownAbbreviation(versionId) ?? ref.label(in: textLang) }

    private var referenceLine: some View {
        Text(heading(fallbackAttribution))
            .font(.subheadline.weight(.semibold))
    }

    private func retry() { reload += 1 }
}

// MARK: - Editor and footnote (shared by note and prayer)

/// TextEditor with a placeholder, card background and a Dynamic Type–scaled minimum height.
struct LibraryTextEditor: View {
    @Binding var text: String
    let placeholder: String
    let minHeight: CGFloat
    var focused: FocusState<Bool>.Binding

    var body: some View {
        TextEditor(text: $text)
            .font(.body)
            .focused(focused)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .frame(minHeight: minHeight)
            .background(ValleyTheme.card, in: RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius, style: .continuous))
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(placeholder)
    }
}

/// "Saved on this phone only", shown while the library has no server to sync to.
struct PhoneOnlyFootnote: View {
    let lang: AppLang

    var body: some View {
        Label(LibraryActionStrings.t(.phoneOnly, lang), systemImage: "iphone")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

#Preview("New note") {
    NavigationStack {
        NoteEditorSheet(ref: .demoPassage, versionId: BibleService.versionId(for: .en), onDone: {})
    }
    .environment(LibraryStore())
    .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
}
