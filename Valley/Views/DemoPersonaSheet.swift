import SwiftUI
import YouVersionPlatform

/// Hidden stage-demo tool. Opened by shaking the phone, or triple-tapping the
/// version row in Settings. Never linked from visible UI.
struct DemoPersonaSheet: View {
    @Environment(LanguageProfileStore.self) private var languageStore
    @Environment(\.dismiss) private var dismiss

    /// Used by the SDK sample "Navigate" screen to jump the Read tab.
    let readerNavigation: BibleReaderNavigation
    let onNavigateReader: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("Switch persona") {
                    ForEach(DemoPersona.allCases) { persona in
                        Button {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            withAnimation(.smooth) { languageStore.switchTo(persona) }
                            dismiss()
                        } label: {
                            PersonaRow(
                                persona: persona,
                                isCurrent: languageStore.currentPersona == persona
                            )
                        }
                    }
                }

                Section {
                    Button("Replay onboarding") {
                        languageStore.resetOnboarding()
                        dismiss()
                    }
                } footer: {
                    Text("Member \(languageStore.currentMemberId.uuidString.prefix(8))… · \(languageStore.profile.primary.rawValue)\(languageStore.profile.effectiveHeart.map { " + \($0.rawValue)" } ?? "")")
                        .monospaced()
                }

                Section("SDK samples") {
                    NavigationLink("Bible card (smoke test)") { CardView() }
                    NavigationLink("Verse of the Day") { VotdContainerView() }
                    NavigationLink("Navigate reader") {
                        NavigateView(navigation: readerNavigation) {
                            dismiss()
                            onNavigateReader()
                        }
                    }
                    NavigationLink("YouVersion sign-in") { ProfileView() }
                }
            }
            .navigationTitle("Demo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct PersonaRow: View {
    let persona: DemoPersona
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(persona.initials)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.accentColor.gradient))
            VStack(alignment: .leading, spacing: 2) {
                Text(persona.name)
                    .foregroundStyle(.primary)
                Text(persona.languageSummary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isCurrent {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Shake detection (works on any screen)

extension Notification.Name {
    static let deviceDidShake = Notification.Name("deviceDidShake")
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake {
            NotificationCenter.default.post(name: .deviceDidShake, object: nil)
        }
    }
}

extension View {
    func onShake(perform action: @escaping () -> Void) -> some View {
        onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in action() }
    }
}
