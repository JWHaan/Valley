import SwiftUI
import YouVersionPlatform

/// One day of a plan as steps: Devotional → Scripture (one step per passage) → Talk It Over.
/// Floating bottom bar: Previous · Complete · Next. Finishing the last step checks the
/// reader in for their group (if this is the group's current plan).
struct DailyReaderView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(\.dismiss) private var dismiss
    @Environment(ContentTranslator.self) private var translator

    @State private var model: DailyReaderModel
    @State private var showDayComplete = false
    @State private var stepDirection: Edge = .trailing
    init(plan: ReadingPlan, day: ReadingPlanDay) {
        _model = State(initialValue: DailyReaderModel(plan: plan, day: day))
    }

    private var lang: AppLang { languages.profile.primary }

    /// Language the day is shown in from the translate button (nil = the reader's own). Picked
    /// once per plan, per member: Day 2 (and the next launch) opens in the language Day 1 was read in.
    private var readIn: LanguageTag? {
        translator.readingChoice(for: model.plan.id, member: languages.currentMemberId)
    }
    private var readInBinding: Binding<LanguageTag?> {
        Binding(get: { translator.readingChoice(for: model.plan.id, member: languages.currentMemberId) },
                set: { translator.setReadingChoice($0, for: model.plan.id, member: languages.currentMemberId) })
    }
    // The Bilingual pill is replaced by the translate button (PlanTranslateMenu), which shows
    // the whole day in one chosen language instead.
    private var secondary: AppLang? { nil }

    /// The day as shown: in the reader's language, or the language picked from the button. Re-read
    /// from the translation cache, so texts that finish translating while the day is open appear
    /// (a shared plan opened before its translation finished).
    private var shownDay: ReadingPlanDay {
        PlanTranslateMenu.day(model.day, of: model.plan, in: readIn ?? lang.rawValue, for: lang, translator: translator)
    }

    /// The language picked from the button, when it is an app language; else the reader's own.
    /// The Bible version and the reader's own labels (step names, Reflect, Next…) follow it, so a
    /// day read in Tamil has no English headings between the Tamil text.
    private var readingLang: AppLang { readIn.flatMap(AppLang.init(rawValue:)) ?? lang }

    /// Shown to multilingual readers, and to anyone reading a plan not written in their language.
    private var showsTranslateButton: Bool {
        languages.profile.isMultilingual || !model.plan.languages.contains { DiscoverSame.lang($0, lang.rawValue) }
    }
    private var isGroupPlan: Bool { group.plan.id == model.plan.canonicalPlanId }

    var body: some View {
        ZStack(alignment: .bottom) {
            stepContent
                .id(model.step)
                .transition(.asymmetric(
                    insertion: .move(edge: stepDirection).combined(with: .opacity),
                    removal: .opacity
                ))

            ReaderControlBar(model: model, lang: readingLang, onComplete: completeStep, onMove: { move(by: $0) })
                .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            StepIndicator(model: model, lang: readingLang) { index in move(to: index) }
        }
        .overlay(alignment: .topTrailing) {
            // One-language readers reading a plan in their own language see no language controls.
            if showsTranslateButton {
                PlanTranslateMenu(plan: model.plan, readIn: readInBinding, uiLang: lang)
                    .padding(.trailing, 16)
                    .padding(.top, 58)
            }
        }
        .overlay {
            if showDayComplete {
                DayCompleteOverlay(day: model.day.day, lang: readingLang) { dismiss() }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .navigationTitle(ReaderStrings.t(.dayOf, readingLang, model.day.day, model.plan.totalDays))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .animation(.spring(duration: 0.35), value: model.stepIndex)
        .animation(.easeInOut(duration: 0.25), value: showDayComplete)
        .sensoryFeedback(.success, trigger: showDayComplete) { _, new in new }
        .onAppear {
            if isGroupPlan { group.currentDay = model.day.day }
        }
        // Translate the plan into the picked language (cached; only missing texts are sent).
        .task(id: readIn) {
            guard let readIn, let app = AppLang(rawValue: readIn),
                  !model.plan.languages.contains(where: { DiscoverSame.lang($0, readIn) }) else { return }
            await translator.prepare(model.plan, to: app, startingWith: model.day.day)
        }
    }

    @ViewBuilder private var stepContent: some View {
        switch model.step {
        case .devotional:
            DevotionalStepView(day: shownDay, primary: lang, secondary: secondary, mode: .off)
                .id(readIn ?? lang.rawValue)
        case .scripture(let index):
            ScriptureStepView(reference: model.day.scripture[index], primary: readingLang,
                              secondary: secondary, mode: .off)
                .id(readingLang)
        case .talkItOver:
            TalkItOverStepView(day: shownDay, primary: lang, labelLang: readingLang, secondary: secondary,
                               showsGroupTalk: isGroupPlan)
        }
    }

    // MARK: Actions

    private func move(by delta: Int) { move(to: model.stepIndex + delta) }

    private func move(to index: Int) {
        guard model.steps.indices.contains(index), index != model.stepIndex else { return }
        stepDirection = index > model.stepIndex ? .trailing : .leading
        model.stepIndex = index
    }

    private func completeStep() {
        stepDirection = .trailing
        let finishedDay = model.completeCurrentStep()
        guard finishedDay else { return }
        if isGroupPlan, !group.isComplete(memberId: languages.currentMemberId, day: model.day.day) {
            Task { await group.markDayComplete(memberId: languages.currentMemberId, day: model.day.day, readLang: lang) }
        }
        showDayComplete = true
    }
}

// MARK: - Steps

private struct DevotionalStepView: View {
    let day: ReadingPlanDay
    let primary: AppLang
    let secondary: AppLang?
    let mode: BilingualSettings.Mode

    /// Top-most visible segment; restored after the bilingual layout changes so the reader
    /// doesn't lose their place.
    @State private var anchor: String?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(day.title.text(primary))
                            .font(.title.weight(.bold))
                        if let secondary, day.title.has(secondary) {
                            Text(day.title.text(secondary))
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.bottom, 20)
                    .id("title")

                    ForEach(day.devotional) { segment in
                        BilingualDevotionalCard(segment: segment, primary: primary,
                                                secondary: secondary, mode: mode)
                            .padding(.bottom, 20)
                            .id(segment.id)
                    }
                }
                .scrollTargetLayout()
                .readerColumn()
            }
            .scrollPosition(id: $anchor, anchor: .top)
            .onChange(of: secondary) { keepPlace(proxy) }
            .onChange(of: mode) { keepPlace(proxy) }
        }
    }

    private func keepPlace(_ proxy: ScrollViewProxy) {
        guard let anchor else { return }
        // Wait one layout pass for the new bilingual layout, then pin the same paragraph.
        DispatchQueue.main.async { proxy.scrollTo(anchor, anchor: .top) }
    }
}

private struct ScriptureStepView: View {
    let reference: ScriptureReference
    let primary: AppLang
    let secondary: AppLang?
    let mode: BilingualSettings.Mode

    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .body) private var scriptureSize: CGFloat = 18

    /// Skip the second card if that language falls back to the same English text (Malay today).
    private var secondaryVersion: AppLang? {
        guard let secondary,
              BibleService.versionId(for: secondary) != BibleService.versionId(for: primary)
        else { return nil }
        return secondary
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(reference.label(primary))
                    .font(.title.weight(.bold))

                if !BibleService.hasNativeVersion(for: primary) {
                    // e.g. Malay: no licensed Malay Bible yet, so the passage below is BSB.
                    Label(VerseActionStrings.t(.noLicensed, primary, primary.displayName, "BSB"),
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let secondaryVersion, mode == .parallel, sizeClass == .regular {
                    HStack(alignment: .top, spacing: 16) {
                        card(primary)
                        card(secondaryVersion)
                    }
                } else {
                    card(primary)
                    if let secondaryVersion {
                        card(secondaryVersion)
                    }
                }

                NavigationLink {
                    ReaderScreenView(initialRef: PassageRef(bookId: reference.book, chapter: reference.chapter,
                                                            verse: reference.verseStart ?? 1))
                } label: {
                    Label(ReaderStrings.t(.readFullChapter, primary), systemImage: "book")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .readerColumn()
        }
    }

    private func card(_ lang: AppLang) -> some View {
        let bibleRef = BibleService.bibleReference(reference.passageRef, lang: lang)
        return VStack(alignment: .leading, spacing: 6) {
            if secondaryVersion != nil {
                Text(lang.displayName.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            BibleCardView(reference: bibleRef, fontSize: scriptureSize)
                .id(bibleRef) // BibleCardView keeps its reference in @State.
        }
    }
}

private struct TalkItOverStepView: View {
    let day: ReadingPlanDay
    let primary: AppLang
    /// Language of the headings and buttons (the day may be shown in another language).
    let labelLang: AppLang
    let secondary: AppLang?
    let showsGroupTalk: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(ReaderStrings.t(.talkItOver, labelLang))
                    .font(.title.weight(.bold))

                ForEach(day.prompts) { prompt in
                    PromptCard(prompt: prompt, primary: primary, labelLang: labelLang, secondary: secondary)
                }

                if showsGroupTalk {
                    NavigationLink {
                        GroupFeedView()
                    } label: {
                        HStack {
                            Label(ReaderStrings.t(.openGroupTalk, labelLang), systemImage: "bubble.left.and.bubble.right.fill")
                                .font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .padding()
                        .background(Color.accentColor.opacity(0.12), in: .rect(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }
            }
            .readerColumn()
        }
    }
}

private struct PromptCard: View {
    let prompt: DiscussionPrompt
    let primary: AppLang
    let labelLang: AppLang
    let secondary: AppLang?

    private var label: (String, String) {
        switch prompt.kind {
        case .reflect: (ReaderStrings.t(.reflect, labelLang), "lightbulb")
        case .discuss: (ReaderStrings.t(.discuss, labelLang), "person.2")
        case .pray: (ReaderStrings.t(.pray, labelLang), "hands.sparkles")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(label.0.uppercased(), systemImage: label.1)
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.accentColor)
            Text(prompt.text.text(primary))
                .font(.body.weight(.medium))
                .lineSpacing(4)
            if let secondary, prompt.text.has(secondary) {
                Text(prompt.text.text(secondary))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 16))
    }
}

// MARK: - Chrome

private struct StepIndicator: View {
    let model: DailyReaderModel
    let lang: AppLang
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(Array(model.steps.enumerated()), id: \.offset) { index, step in
                    Capsule()
                        .fill(fill(step: step, index: index))
                        .frame(height: 4)
                        .contentShape(.rect.inset(by: -10))
                        .onTapGesture { onSelect(index) }
                }
            }
            Text(title(model.step))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func fill(step: PlanStep, index: Int) -> Color {
        if index == model.stepIndex { return .accentColor }
        return model.isComplete(step) ? Color.accentColor.opacity(0.45) : Color.secondary.opacity(0.2)
    }

    private func title(_ step: PlanStep) -> String {
        switch step {
        case .devotional:
            return ReaderStrings.t(.devotional, lang).uppercased()
        case .scripture(let i):
            let count = model.day.scripture.count
            let base = ReaderStrings.t(.scripture, lang).uppercased()
            return count > 1 ? "\(base) \(i + 1)/\(count) · \(model.day.scripture[i].label(lang))" : "\(base) · \(model.day.scripture[i].label(lang))"
        case .talkItOver:
            return ReaderStrings.t(.talkItOver, lang).uppercased()
        }
    }
}

private struct ReaderControlBar: View {
    let model: DailyReaderModel
    let lang: AppLang
    let onComplete: () -> Void
    let onMove: (Int) -> Void

    var body: some View {
        let done = model.isComplete(model.step)
        HStack(spacing: 0) {
            Button { onMove(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.title3.weight(.semibold))
                    .frame(width: 52, height: 52)
            }
            .disabled(model.isFirst)
            .accessibilityLabel(ReaderStrings.t(.previous, lang))

            Button {
                if done { onMove(1) } else { onComplete() }
            } label: {
                Label(centerTitle(done: done), systemImage: done ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    // The app tint is ink (white in dark mode), so a white label vanished on it there.
                    .foregroundStyle(done ? Color.green : Color(.systemBackground))
                    .background(done ? Color.green.opacity(0.15) : ValleyTheme.ink, in: .capsule)
            }
            .disabled(done && model.isLast)
            .contentTransition(.symbolEffect(.replace))

            Button { onMove(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.title3.weight(.semibold))
                    .frame(width: 52, height: 52)
            }
            .disabled(model.isLast)
            .accessibilityLabel(ReaderStrings.t(.next, lang))
        }
        .buttonStyle(.plain)
        .padding(6)
        .background(.regularMaterial, in: .capsule)
        .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        .padding(.horizontal, 20)
    }

    private func centerTitle(done: Bool) -> String {
        if done { return model.isLast ? ReaderStrings.t(.completeStep, lang) : ReaderStrings.t(.next, lang) }
        return model.isLast ? ReaderStrings.t(.finishDay, lang) : ReaderStrings.t(.completeStep, lang)
    }
}

private struct DayCompleteOverlay: View {
    let day: Int
    let lang: AppLang
    let onDone: () -> Void

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(.green)
                    .symbolEffect(.bounce, options: .nonRepeating)
                Text(ReaderStrings.t(.dayComplete, lang, day))
                    .font(.title.weight(.bold))
                Text(ReaderStrings.t(.dayCompleteBody, lang))
                    .foregroundStyle(.secondary)
                Button(ReaderStrings.t(.backToPlan, lang), action: onDone)
                    .buttonStyle(.borderedProminent)
                    .tint(ValleyTheme.accent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .padding(.top, 8)
            }
            .padding(32)
            .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Layout

private extension View {
    /// Comfortable reading measure, room for the floating pill above and bar below.
    func readerColumn() -> some View {
        self
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.top, 52)
            .padding(.bottom, 120)
    }
}
