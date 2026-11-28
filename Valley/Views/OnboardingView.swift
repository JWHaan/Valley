import SwiftUI

/// Lane C: "Which languages do you live in?" One screen, shown once.
///
/// Until a reading language is chosen, the heading asks the question in all four languages
/// (the device's own language first, when it is one of ours). Once one is chosen, the whole
/// screen speaks that language.
struct OnboardingView: View {
    @Environment(LanguageProfileStore.self) private var languageStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `nil` until the reader picks the language they read the Bible in.
    @State private var primary: AppLang?
    /// `nil` here means "not chosen yet"; `.some(nil)` means "Just one language".
    @State private var heartChoice: AppLang?? = nil

    /// Language of the screen's own words: the chosen primary, else the device language.
    private var uiLang: AppLang { primary ?? Self.deviceLanguage }
    private var canContinue: Bool { primary != nil && heartChoice != nil }
    private var motion: Animation? { reduceMotion ? nil : .snappy }

    var body: some View {
        List {
            Section {
                OnboardingHeading(chosen: primary, uiLang: uiLang)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 12, leading: 4, bottom: 4, trailing: 4))
            }

            Section {
                ForEach(AppLang.allCases) { lang in
                    LanguageRow(lang: lang, isSelected: primary == lang) {
                        withAnimation(motion) {
                            primary = lang
                            if heartChoice == .some(lang) { heartChoice = nil }
                        }
                    }
                }
            } header: {
                StepHeader(number: 1, title: OnboardingStrings.t(.readIn, uiLang))
            } footer: {
                Text(OnboardingStrings.t(.readInFooter, uiLang))
            }

            if let primary {
                Section {
                    LanguageRow(
                        title: OnboardingStrings.t(.justOne, uiLang),
                        subtitle: OnboardingStrings.t(.keepSimple, uiLang),
                        isSelected: heartChoice == .some(nil)
                    ) {
                        withAnimation(motion) { heartChoice = .some(nil) }
                    }

                    ForEach(AppLang.allCases.filter { $0 != primary }) { lang in
                        LanguageRow(lang: lang, isSelected: heartChoice == .some(lang)) {
                            withAnimation(motion) { heartChoice = .some(lang) }
                        }
                    }
                } header: {
                    StepHeader(number: 2, title: OnboardingStrings.t(.prayIn, uiLang))
                } footer: {
                    Text(OnboardingStrings.t(.optionalHeart, uiLang))
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .listStyle(.insetGrouped)
        .safeAreaInset(edge: .bottom) { continueBar }
        // The app's `.tint(.primary)` is white in Dark, which would hide the white step numbers.
        .tint(ValleyTheme.accent)
    }

    // MARK: Continue

    private var continueBar: some View {
        VStack(spacing: 8) {
            if !canContinue {
                Text(OnboardingStrings.t(primary == nil ? .chooseReading : .choosePraying, uiLang))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .transition(.opacity)
            }
            Button {
                guard let primary, let heartChoice else { return }
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                withAnimation(reduceMotion ? nil : .smooth) {
                    languageStore.completeOnboarding(primary: primary, heart: heartChoice)
                }
            } label: {
                Text(OnboardingStrings.t(.continueButton, uiLang))
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 22)
            }
            .modifier(ProminentButtonStyle())
            .controlSize(.large)
            .disabled(!canContinue)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .animation(motion, value: canContinue)
    }

    // MARK: Device language

    /// The first of the device's preferred languages that Valley supports, else English.
    /// Traditional Chinese is skipped rather than shown as Simplified.
    private static var deviceLanguage: AppLang {
        for identifier in Locale.preferredLanguages {
            let language = Locale.Language(identifier: identifier)
            switch language.languageCode?.identifier {
            case "en": return .en
            case "zh" where language.script?.identifier != "Hant": return .zhHans
            case "ms": return .ms
            case "ta": return .ta
            default: continue
            }
        }
        return .en
    }
}

/// The question, stacked in all four languages before a choice; only the chosen language after.
private struct OnboardingHeading: View {
    let chosen: AppLang?
    let uiLang: AppLang

    private static let order: [AppLang] = [.en, .zhHans, .ms, .ta]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(OnboardingStrings.t(.heading, uiLang))
                .font(.title2.bold())
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if chosen == nil {
                ForEach(Self.order.filter { $0 != uiLang }) { lang in
                    Text(OnboardingStrings.t(.heading, lang))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .environment(\.locale, lang.locale)
                        .transition(.opacity)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textCase(nil)
    }
}

private struct StepHeader: View {
    let number: Int
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Text(number, format: .number)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(minWidth: 20, minHeight: 20)
                .background(Circle().fill(.tint))
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .textCase(nil)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.bottom, 2)
    }
}

/// Liquid Glass prominent button on iOS 26 and later; the bordered prominent style before that.
private struct ProminentButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.buttonStyle(.glassProminent)
        } else {
            content.buttonStyle(.borderedProminent)
        }
    }
}

/// A tappable list row with a trailing checkmark.
struct LanguageRow: View {
    let title: String
    let subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    init(lang: AppLang, isSelected: Bool, action: @escaping () -> Void) {
        self.title = lang.displayName
        self.subtitle = lang == .en ? nil : lang.englishName
        self.isSelected = isSelected
        self.action = action
    }

    init(title: String, subtitle: String?, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    OnboardingView()
        .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
}
