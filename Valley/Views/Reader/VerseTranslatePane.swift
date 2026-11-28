import SwiftUI
import YouVersionPlatform

// W1-2 (PLAN 2.9). The other-language tile's destination, pushed inside VerseActionSheet.
//
// - Always shows the selected verse first, as the reader sees it (licensed, with abbreviation
//   and copyright), with its own VersePlaceholder.
// - `.licensed(heart)`: PeekContent below it (heart-language licensed text, with copyright).
// - `.studyAid(t)`: a "No licensed … Bible" notice above the verse and the dashed StudyAidPanel
//   below it. The panel's machine output is labelled "Machine translation · study aid, not
//   Scripture", is not selectable, and has no Copy or Share.

struct VerseTranslatePane: View {
    let ref: PassageRef
    let target: TranslateTarget

    @Environment(LanguageProfileStore.self) private var profileStore

    @State private var meta: PaneMeta?
    @State private var reloadToken = 0
    /// Scripture size that follows Dynamic Type (the SDK's fontSize is a fixed point size).
    @ScaledMetric(relativeTo: .body) private var scriptureSize: CGFloat = 19

    init(ref: PassageRef, target: TranslateTarget) {
        self.ref = ref
        self.target = target
    }

    private var primary: AppLang { profileStore.profile.primary }
    /// UI language (ground rule 6).
    private var lang: AppLang { primary }

    private var metaKey: String { "\(ref.id)|\(primary.rawValue)" }
    private var currentMeta: PaneMeta? { meta?.key == metaKey ? meta : nil }

    /// Abbreviation of the version being read, "—" until loaded (ground rule 9).
    private var primaryAbbr: String { currentMeta?.abbreviation ?? "—" }

    /// For the "You're reading …" notice: the loaded abbreviation, else "BSB" when the reader is
    /// on the BSB fallback (en, ms), else "—" so we never name a version they are not reading.
    private var readingAbbr: String {
        if let abbr = currentMeta?.abbreviation { return abbr }
        return BibleService.versionId(for: primary) == BibleService.defaultVersionId ? "BSB" : "—"
    }

    private var verseLabel: String { currentMeta?.label ?? ref.label(in: primary) }

    private var title: String {
        switch target {
        case .licensed(let heart): heart.displayName
        case .studyAid: VerseActionStrings.t(.translate, lang)
        case .none: verseLabel
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if case .studyAid(let missing) = target {
                    Label(VerseActionStrings.t(.noLicensed, lang, missing.displayName, readingAbbr),
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(ValleyTheme.metaText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                selectedVerse

                switch target {
                case .licensed(let heart):
                    Divider()
                    // The selected verse above already shows the reader's language; show only the heart one.
                    PeekContent(ref: ref, primary: primary, heart: heart, showsPrimary: false)
                case .studyAid(let aidTarget):
                    StudyAidPanel(ref: ref,
                                  primary: primary,
                                  target: aidTarget,
                                  sourceAbbr: readingAbbr)
                case .none:
                    EmptyView()
                }
            }
            .padding(.horizontal, ValleyTheme.margin)
            .padding(.vertical, 12)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: metaKey) { await loadMeta() }
    }

    // MARK: Selected verse (licensed, as the reader sees it)

    private var selectedVerse: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: "\(verseLabel) · \(primaryAbbr)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ValleyTheme.metaText)
                .accessibilityAddTraits(.isHeader)

            let bref = BibleService.bibleReference(ref, lang: primary)
            let abbr = primaryAbbr
            let uiLang = lang
            BibleTextView(bref,
                          textOptions: BibleTextOptions(fontSize: scriptureSize, renderHeadlines: false),
                          selectedVerses: .constant([]),
                          placeholder: { phase in
                              AnyView(VersePlaceholder(phase: phase, versionLabel: abbr, lang: uiLang,
                                                       onRetry: { reloadToken += 1 }))
                          })
                .id("\(bref)|\(reloadToken)|\(scriptureSize)")

            if let caption = currentMeta?.copyright {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(ValleyTheme.metaText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Label, abbreviation and copyright, each bounded; failures fall back per ground rule 9.
    private func loadMeta() async {
        let key = metaKey
        let startRef = ref
        let p = primary
        async let label = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.localizedLabel(for: startRef, lang: p)
        }
        async let abbreviation = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: p)
        }
        async let copyright = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.copyrightCaption(for: p)
        }
        let (l, a, c) = await (label, abbreviation, copyright)
        guard !Task.isCancelled, startRef == ref, key == metaKey else { return }
        // localizedLabel returns the USFM label ("ROM 8:28") when it fails; use our own names then.
        let shownLabel: String? = if let l, !l.isEmpty, l != startRef.usfmLabel { l } else { nil }
        meta = PaneMeta(key: key, label: shownLabel, abbreviation: a, copyright: c)
    }
}

private struct PaneMeta: Equatable {
    let key: String
    let label: String?
    let abbreviation: String?
    let copyright: String?
}

// MARK: - Study aid panel

/// Dashed panel holding machine-translated text. Its first element is always the
/// "Machine translation · study aid, not Scripture" line. No Copy, no Share, no selection.
private struct StudyAidPanel: View {
    let ref: PassageRef
    let primary: AppLang
    let target: AppLang
    let sourceAbbr: String

    @State private var slow = false
    /// Bumped by Try again; part of the task id so the retry is cancelled and restarted with the view.
    @State private var attempt = 0

    private var lang: AppLang { primary }
    private var source: AppLang { sourceLanguage(forReading: primary) }
    private var phase: StudyAidPhase { StudyAidService.shared.phase(for: ref, primary: primary, target: target) }
    private var taskKey: String { "\(ref.id)|\(target.rawValue)|\(attempt)" }

    private var labelText: String { VerseActionStrings.t(.studyAidLabel, lang) }
    private var footerText: String {
        VerseActionStrings.t(.studyAidSource, lang, "\(source.displayName) (\(sourceAbbr))")
    }

    private var statusText: String {
        switch phase {
        case .idle, .loadingSource, .translating:
            slow ? ShellStrings.t(.stillWorking, lang) : VerseActionStrings.t(.translating, lang)
        case .failed:
            Connectivity.shared.isOffline ? VerseActionStrings.t(.offlineAid, lang) : ShellStrings.t(.failed, lang)
        case .notPermitted:
            VerseActionStrings.t(.notPermitted, lang)
        case .done(let text):
            text
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                // The honesty label is the panel's first line and never animates.
                Label {
                    Text(labelText)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(ValleyTheme.studyAidStroke)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(ValleyTheme.metaText)

                content
                    .transition(.opacity)

                Text(footerText)
                    .font(.caption)
                    .foregroundStyle(ValleyTheme.metaText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(labelText). \(statusText). \(footerText)")

            if phase == .failed {
                RetryButton(lang: lang) {
                    slow = false
                    attempt += 1
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(ValleyTheme.studyAidStroke, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
        }
        .textSelection(.disabled)
        // The machine text crossfades in over the spinner; a plain fade under Reduce Motion.
        .valleyAnimation(ValleyMotion.standard, value: phase)
        .task(id: taskKey) { await run() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .idle, .loadingSource, .translating:
            HStack(spacing: 8) {
                ProgressView()
                Text(statusText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(minHeight: 44, alignment: .leading)
        case .failed, .notPermitted:
            Text(statusText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .done(let text):
            // Sans body text on purpose: this is not Scripture and must not look like it.
            Text(text)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Loads (or retries) with the "Still working…" timer in the same task.
    private func run() async {
        slow = false
        let timer = Task { @MainActor in
            try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
            guard !Task.isCancelled else { return }
            slow = true
        }
        defer { timer.cancel() }
        let service = StudyAidService.shared
        let isRetry = attempt > 0
        await withTaskCancellationHandler {
            if isRetry {
                await service.retry(ref, primary: primary, target: target)
            } else {
                await service.load(ref, primary: primary, target: target)
            }
        } onCancel: {
            timer.cancel()
        }
    }
}
