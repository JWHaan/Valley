import SwiftUI

/// Lane C: "Which languages do you live in?" One screen, shown once.
struct OnboardingView: View {
    @Environment(LanguageProfileStore.self) private var languageStore

    @State private var primary: AppLang = .en
    /// `nil` here means "not chosen yet"; `.some(nil)` means "Just one language".
    @State private var heartChoice: AppLang?? = nil

    private var canContinue: Bool { heartChoice != nil }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(AppLang.allCases) { lang in
                        LanguageRow(lang: lang, isSelected: primary == lang) {
                            withAnimation(.snappy) {
                                primary = lang
                                if heartChoice == .some(lang) { heartChoice = nil }
                            }
                        }
                    }
                } header: {
                    StepHeader(number: 1, title: "I read in")
                } footer: {
                    Text("Plans, devotionals and your group's comments will appear in this language.")
                }

                Section {
                    LanguageRow(
                        title: "Just one language",
                        subtitle: "Keep the app simple",
                        isSelected: heartChoice == .some(nil)
                    ) {
                        withAnimation(.snappy) { heartChoice = .some(nil) }
                    }

                    ForEach(AppLang.allCases.filter { $0 != primary }) { lang in
                        LanguageRow(lang: lang, isSelected: heartChoice == .some(lang)) {
                            withAnimation(.snappy) { heartChoice = .some(lang) }
                        }
                    }
                } header: {
                    StepHeader(number: 2, title: "I pray in")
                } footer: {
                    Text("Optional. Touch and hold any verse to see it in this language without losing your place.")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Which languages do you live in?")
            .navigationBarTitleDisplayMode(.large)
            .safeAreaInset(edge: .bottom) {
                Button {
                    guard let heartChoice else { return }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.smooth) {
                        languageStore.completeOnboarding(primary: primary, heart: heartChoice)
                    }
                } label: {
                    Text("Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!canContinue)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.bar)
            }
        }
    }
}

private struct StepHeader: View {
    let number: Int
    let title: LocalizedStringKey

    var body: some View {
        HStack(spacing: 8) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(.tint))
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .textCase(nil)
        }
        .padding(.bottom, 2)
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
