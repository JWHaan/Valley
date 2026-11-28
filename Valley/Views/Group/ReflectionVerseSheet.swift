import SwiftUI
import YouVersionPlatform

// PLAN W1-7. Opened from the verse chip on a group reflection. Shows the verse in the reader's own
// licensed Bible and, only for a reader who also reads the author's language (and that language
// uses a different version), in the author's licensed Bible too. Licensed text only: this sheet
// never machine-translates Scripture.

struct ReflectionVerseSheet: View {
    private let ref: PassageRef
    private let authorLang: AppLang
    private let authorName: String

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    init(ref: PassageRef, authorLang: AppLang, authorName: String) {
        self.ref = ref
        self.authorLang = authorLang
        self.authorName = authorName
    }

    private var profile: LanguageProfile { languages.profile }
    private var lang: AppLang { profile.primary }

    /// The author's Bible appears only for a reader who reads the author's language as well, and
    /// only when it is a different version from the reader's own.
    private var showsAuthorBible: Bool {
        profile.isMultilingual
            && [profile.primary, profile.effectiveHeart].contains(authorLang)
            && BibleService.versionId(for: authorLang) != BibleService.versionId(for: profile.primary)
    }

    private var displayAuthorName: String {
        let trimmed = authorName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "—" : trimmed
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ReflectionVersionSection(ref: ref, versionLang: lang, uiLang: lang) { abbr in
                        CommunityStrings.t(.inYourBible, lang, abbr)
                    }

                    if showsAuthorBible {
                        Divider()
                        ReflectionVersionSection(ref: ref, versionLang: authorLang, uiLang: lang) { abbr in
                            CommunityStrings.t(.inAuthorBible, lang, displayAuthorName, abbr)
                        }
                    }

                    Button {
                        dismiss()
                        router.openInBible(ref)
                    } label: {
                        Label(ShellStrings.t(.openInBible, lang), systemImage: "book")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ValleyTheme.accent)
                }
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle(ref.label(in: lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(ShellStrings.t(.close, lang)) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// One licensed version of the verse: heading with the version abbreviation, the canonical
/// licensed BibleTextView (PLAN 2.8) with VersePlaceholder, and the version's copyright line.
private struct ReflectionVersionSection: View {
    let ref: PassageRef
    /// The language whose Valley version is shown (BibleService.versionId(for:)).
    let versionLang: AppLang
    /// The reader's UI language.
    let uiLang: AppLang
    let heading: (String) -> String

    @State private var abbreviation: String?
    @State private var copyright: String?
    @State private var reloadToken = 0
    @ScaledMetric(relativeTo: .body) private var fontSize: CGFloat = 19

    init(ref: PassageRef, versionLang: AppLang, uiLang: AppLang, heading: @escaping (String) -> String) {
        self.ref = ref
        self.versionLang = versionLang
        self.uiLang = uiLang
        self.heading = heading
    }

    private var abbr: String { abbreviation ?? "—" }
    private var lang: AppLang { uiLang }

    /// What the metadata task loads; a retry (reloadToken) loads it again.
    private struct LoadKey: Hashable {
        let refId: String
        let versionLang: AppLang
        let token: Int
    }

    var body: some View {
        let bref = BibleService.bibleReference(ref, lang: versionLang)
        let opts = BibleTextOptions(fontSize: fontSize, renderHeadlines: false)

        VStack(alignment: .leading, spacing: 10) {
            Text(heading(abbr))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            BibleTextView(bref,
                          textOptions: opts,
                          selectedVerses: .constant([]),
                          placeholder: { phase in
                              AnyView(VersePlaceholder(phase: phase, versionLabel: abbr, lang: lang,
                                                       onRetry: { reloadToken += 1 }))
                          })
                .id("\(bref)|\(reloadToken)")

            if let copyright {
                Text(copyright)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task(id: LoadKey(refId: ref.id, versionLang: versionLang, token: reloadToken)) {
            await loadMetadata()
        }
    }

    /// Abbreviation and copyright caption, each bounded by VerseTiming.deadline. On failure the
    /// abbreviation stays "—" and the caption is omitted; the verse text has its own retry.
    private func loadMetadata() async {
        let startedRef = ref
        let startedLang = versionLang
        async let fetchedAbbr = withDeadline(VerseTiming.deadline) {
            await BibleService.abbreviation(for: startedLang)
        }
        async let fetchedCopyright = withDeadline(VerseTiming.deadline) {
            await BibleService.copyrightCaption(for: startedLang)
        }
        let (abbrResult, copyrightResult) = await (fetchedAbbr, fetchedCopyright)
        guard !Task.isCancelled, startedRef == ref, startedLang == versionLang else { return }
        if let abbrResult, !abbrResult.isEmpty { abbreviation = abbrResult }
        if let copyrightResult, !copyrightResult.isEmpty { copyright = copyrightResult }
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            ReflectionVerseSheet(ref: .demoPassage, authorLang: .zhHans, authorName: "Ah Ma")
        }
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview.reflection") ?? .standard))
        .environment(AppRouter())
}
