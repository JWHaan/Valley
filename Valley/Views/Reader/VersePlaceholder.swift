import SwiftUI
import YouVersionPlatform

// Shared contract (PLAN 2.8). W0 owns this file.
// The one placeholder for every licensed BibleTextView in new code. While the SDK is loading it
// shows "Loading <version>…", then "Still working…" after VerseTiming.slowAfter, then the failure
// text and Try again after VerseTiming.deadline.

struct VersePlaceholder: View {
    private let phase: BibleTextLoadingPhase
    private let versionLabel: String
    private let lang: AppLang
    private let onRetry: () -> Void

    private enum Wait { case loading, slow, gaveUp }
    @State private var wait: Wait = .loading

    init(phase: BibleTextLoadingPhase, versionLabel: String, lang: AppLang, onRetry: @escaping () -> Void) {
        self.phase = phase
        self.versionLabel = versionLabel
        self.lang = lang
        self.onRetry = onRetry
    }

    var body: some View {
        content
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .inactive, .loading:
            switch wait {
            case .loading, .slow:
                HStack(spacing: 8) {
                    ProgressView()
                    Text(wait == .slow
                         ? ShellStrings.t(.stillWorking, lang)
                         : VerseActionStrings.t(.loadingVersion, lang, versionLabel))
                }
                .task {
                    // Cancelled with the view; the SDK replaces this placeholder when text arrives.
                    try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
                    guard !Task.isCancelled else { return }
                    wait = .slow
                    try? await Task.sleep(for: .seconds(VerseTiming.deadline - VerseTiming.slowAfter))
                    guard !Task.isCancelled else { return }
                    wait = .gaveUp
                }
            case .gaveUp:
                failure
            }
        case .failed:
            failure
        case .notPermitted:
            Text(VerseActionStrings.t(.notPermitted, lang))
        }
    }

    private var failure: some View {
        HStack(spacing: 12) {
            Text(ShellStrings.failure(lang))
            RetryButton(lang: lang) {
                wait = .loading
                onRetry()
            }
        }
    }
}

// Shared Try again control for every failed state (PLAN 2.8, deadline rule).
// The 44 pt minimum sits inside the label so the whole bezel is the hit area. A frame applied
// outside a Button only adds empty layout space that does not receive taps.
struct RetryButton: View {
    private let lang: AppLang
    private let action: () -> Void

    init(lang: AppLang, action: @escaping () -> Void) {
        self.lang = lang
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(ShellStrings.t(.retry, lang))
                .frame(minWidth: 44, minHeight: 44)
                .padding(.horizontal, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}
