import SwiftUI

/// "Your languages": the one place to edit the language profile (opened from You > Profile and
/// from Settings). Below the pickers, "What this changes" says in plain words what the current
/// profile does across the app. It is recomputed live, and the verse line uses
/// `TranslateTarget.resolve`, the same rule the verse sheet uses.
struct LanguageProfileForm: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var abbreviation: AbbreviationState = .loading
    @State private var reloadToken = 0

    init() {}

    private var profile: LanguageProfile { languages.profile }
    private var lang: AppLang { profile.primary }

    var body: some View {
        Form {
            Section {
                Picker(selection: Binding(
                    get: { languages.profile.primary },
                    set: { languages.setPrimary($0) }
                )) {
                    ForEach(AppLang.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                } label: {
                    Label(YouStrings.t(.readingLanguage, lang), systemImage: "book")
                }

                Picker(selection: Binding(
                    get: { languages.profile.effectiveHeart },
                    set: { languages.setHeart($0) }
                )) {
                    Text(YouStrings.t(.justOne, lang)).tag(AppLang?.none)
                    ForEach(AppLang.allCases.filter { $0 != profile.primary }) { option in
                        Text(option.displayName).tag(AppLang?.some(option))
                    }
                } label: {
                    Label(YouStrings.t(.heartLanguage, lang), systemImage: "heart")
                }
            }

            Section {
                bibleLine
                verseLine
                if profile.isMultilingual {
                    changeLine(YouStrings.t(.cPlan, lang), systemImage: "calendar")
                    changeLine(YouStrings.t(.cGroup, lang, profile.primary.displayName), systemImage: "person.3")
                } else {
                    changeLine(YouStrings.t(.cOneLanguage, lang), systemImage: "eye.slash")
                }
                changeLine(YouStrings.t(.cMenus, lang, profile.primary.displayName), systemImage: "textformat")
            } header: {
                Text(YouStrings.t(.whatChanges, lang))
            }
        }
        .navigationTitle(YouStrings.t(.languagesTitle, lang))
        .animation(reduceMotion ? nil : .snappy, value: profile)
        .task(id: AbbreviationRequest(lang: profile.primary, token: reloadToken)) {
            await loadAbbreviation(for: profile.primary)
        }
    }

    // MARK: Lines

    /// "Bible tab: English · BSB", or the fallback line when the reading language has no
    /// licensed Bible (Malay reads BSB).
    private var bibleLine: some View {
        let abbr = abbreviation.text ?? "—"
        let text = bibleLineText(abbr)
        // VoiceOver hears the state in place of the dash while the abbreviation loads or after it fails.
        let spokenAbbr = abbreviation.text
            ?? (abbreviation == .failed ? ShellStrings.failure(lang) : ShellStrings.t(.loading, lang))
        let spokenText = bibleLineText(spokenAbbr)

        return VStack(alignment: .leading, spacing: 6) {
            Label {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(text)
                        .fixedSize(horizontal: false, vertical: true)
                    if abbreviation == .loading || abbreviation == .slow {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityHidden(true)
                    }
                }
            } icon: {
                Image(systemName: "book.closed")
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(spokenText)

            switch abbreviation {
            case .slow:
                Text(ShellStrings.t(.stillWorking, lang))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case .failed:
                HStack(spacing: 12) {
                    Text(ShellStrings.failure(lang))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    RetryButton(lang: lang) { reloadToken += 1 }
                }
            case .loading, .loaded:
                EmptyView()
            }
        }
    }

    /// What tapping a verse offers, from the same rule the verse sheet uses.
    @ViewBuilder
    private var verseLine: some View {
        switch TranslateTarget.resolve(for: profile) {
        case .licensed(let other):
            changeLine(YouStrings.t(.cVerseLicensed, lang, other.displayName), systemImage: "character.bubble")
        case .studyAid(let other):
            changeLine(YouStrings.t(.cVerseAid, lang, other.displayName), systemImage: "translate")
        case .none:
            changeLine(YouStrings.t(.cVerseNone, lang), systemImage: "hand.tap")
        }
    }

    private func changeLine(_ text: String, systemImage: String) -> some View {
        Label {
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Abbreviation

    private func bibleLineText(_ abbr: String) -> String {
        BibleService.hasNativeVersion(for: lang)
            ? YouStrings.t(.cBible, lang, lang.displayName, abbr)
            : YouStrings.t(.cBibleFallback, lang, lang.displayName, abbr)
    }

    /// Loads the abbreviation of the version the reading language opens, bounded by the deadline:
    /// loading at once, "Still working…" from `VerseTiming.slowAfter`, failed + Try again at
    /// `VerseTiming.deadline`. A stale result (the language changed meanwhile) is dropped.
    private func loadAbbreviation(for target: AppLang) async {
        abbreviation = .loading
        let slowTimer = Task { @MainActor in
            try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
            guard !Task.isCancelled, abbreviation == .loading else { return }
            abbreviation = .slow
        }
        defer { slowTimer.cancel() }

        let result = await withDeadline(VerseTiming.deadline) {
            await BibleService.abbreviation(for: target)
        }
        guard !Task.isCancelled, target == languages.profile.primary else { return }
        if let result, !result.isEmpty {
            abbreviation = .loaded(result)
        } else {
            abbreviation = .failed
        }
    }
}

private enum AbbreviationState: Equatable {
    case loading, slow, loaded(String), failed

    var text: String? {
        if case .loaded(let value) = self { return value }
        return nil
    }
}

private struct AbbreviationRequest: Hashable {
    let lang: AppLang
    let token: Int
}

#Preview {
    NavigationStack {
        LanguageProfileForm()
    }
    .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
}
