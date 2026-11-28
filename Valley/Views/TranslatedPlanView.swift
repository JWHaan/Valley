import SwiftUI

// OWNER: Kynaston.
// Opens any ReadingPlan in the reader's chosen language, even one that was only ever written
// in another language (e.g. a friend's Spanish plan). Plans already written in the reader's
// language pass straight through with no extra UI, so one-language readers see nothing new.

struct TranslatedPlanView: View {
    let plan: ReadingPlan

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(ContentTranslator.self) private var translator
    @State private var showOriginal = false

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        let source = translator.sourceLanguage(of: plan, for: lang)
        let shown = (source == nil || showOriginal) ? plan : translator.localized(plan, to: lang)

        PlanDetailView(plan: shown)
            .safeAreaInset(edge: .top, spacing: 0) {
                if let source {
                    TranslationBanner(
                        sourceName: ContentTranslator.displayName(of: source, in: lang),
                        progress: translator.progress(of: plan, to: lang),
                        showOriginal: $showOriginal,
                        lang: lang,
                        onRetry: { Task { await translator.retry(plan, to: lang) } }
                    )
                }
            }
            .task(id: lang) {
                await translator.prepare(plan, to: lang)
            }
    }
}

/// Quiet one-line bar: "Translating from Spanish… 4/18" → "Translated from Spanish · View original".
/// If some texts failed (the rest translated), Try again sits beside View original.
struct TranslationBanner: View {
    let sourceName: String
    let progress: ContentTranslator.PlanProgress?
    @Binding var showOriginal: Bool
    let lang: AppLang
    let onRetry: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "translate")
                .foregroundStyle(Color.accentColor)

            if let progress, !progress.isFinished {
                Text(PlanStrings.t(.translatingFrom, lang, sourceName))
                Spacer(minLength: 4)
                ProgressView(value: Double(progress.done + progress.failed), total: Double(max(progress.total, 1)))
                    .frame(width: 60)
            } else if let progress, progress.done == 0, progress.failed > 0 {
                Text(PlanStrings.t(.translateFailed, lang))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button(PlanStrings.t(.retry, lang), action: onRetry)
                    .fontWeight(.semibold)
            } else {
                Text(showOriginal ? PlanStrings.t(.writtenIn, lang, sourceName)
                                  : PlanStrings.t(.translatedFrom, lang, sourceName))
                Spacer(minLength: 4)
                if let progress, progress.failed > 0, !showOriginal {
                    Button(PlanStrings.t(.retry, lang), action: onRetry)
                        .fontWeight(.semibold)
                }
                Button(PlanStrings.t(showOriginal ? .showTranslation : .viewOriginal, lang)) {
                    withValleyAnimation { showOriginal.toggle() }
                }
                .fontWeight(.semibold)
            }
        }
        .font(.footnote)
        .foregroundStyle(ValleyTheme.metaText)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
        .valleyAnimation(value: progress)
    }
}

/// "Shared with you" card on the Plan tab: plans friends sent, in whatever language they wrote them.
/// Only multilingual readers see the plan's language on the card; inside the plan, the banner
/// always says where the translation came from.
struct SharedPlansCard: View {
    let lang: AppLang

    @Environment(ContentTranslator.self) private var translator
    @Environment(LanguageProfileStore.self) private var languages

    var body: some View {
        let plan = SharedPlanData.plan
        let sourceName = languages.isMultilingual
            ? plan.languages.first.map { ContentTranslator.displayName(of: $0, in: lang) }
            : nil

        VStack(alignment: .leading, spacing: 10) {
            Text(PlanStrings.t(.sharedWithYou, lang).uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(ValleyTheme.metaText)

            NavigationLink {
                TranslatedPlanView(plan: plan)
            } label: {
                HStack(spacing: 12) {
                    Circle()
                        .fill(ValleyTheme.accentSoft)
                        .frame(width: 40, height: 40)
                        .overlay {
                            Text(String(SharedPlanData.sharedBy.prefix(1)))
                                .font(.headline)
                                .foregroundStyle(ValleyTheme.accentText)
                        }
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        // Shows the translated title once the plan has been opened and translated.
                        Text(translator.text(plan.title, in: lang))
                            .font(.headline)
                            .foregroundStyle(.primary)
                        HStack(spacing: 4) {
                            Text(PlanStrings.t(.sharedPlan, lang, SharedPlanData.sharedBy))
                            if let sourceName {
                                Text("·")
                                Text(sourceName)
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(ValleyTheme.metaText)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding()
                .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.valleyPress)
        }
    }
}
