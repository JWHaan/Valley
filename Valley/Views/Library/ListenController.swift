import SwiftUI
import Observation
import AVFoundation

// PLAN 2.11.5 (W1-10). Device text-to-speech for a chapter of licensed text. This is the phone's
// own voice reading the words, not a recorded Bible, and the bar says so every time it plays.

@MainActor @Observable final class ListenController: NSObject {
    static let shared = ListenController()

    private(set) var isSpeaking: Bool = false
    private(set) var currentRef: PassageRef?
    private(set) var unavailableMessage: String?   // no voice for the text's language, or the chapter failed to load
    /// True while the chapter text is loading, before speech starts.
    private(set) var isPreparing: Bool = false
    /// True once preparing has taken longer than VerseTiming.slowAfter.
    private(set) var isSlow: Bool = false
    /// "Romans 8 · BSB" for the chapter being read.
    private(set) var nowReading: String?

    var isActive: Bool { isSpeaking || isPreparing }

    private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var currentUtterance: AVSpeechUtterance?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var sessionActive = false

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func play(chapter: PassageRef, lang: AppLang) {
        stop()
        let ref = chapter.chapterOnly
        let textLang = BibleService.hasNativeVersion(for: lang) ? lang : .en
        generation += 1
        let gen = generation
        currentRef = ref
        isPreparing = true

        // The controller is a process-wide singleton, so these tasks capture it strongly.
        loadTask = Task {
            let slowTimer = Task {
                try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
                guard !Task.isCancelled, self.generation == gen, self.isPreparing else { return }
                self.isSlow = true
            }
            async let text = VerseText.plain(ref, lang: textLang)
            async let label = withDeadline(VerseTiming.deadline) { () async -> String? in
                await BibleService.localizedLabel(for: ref, lang: textLang)
            }
            async let abbreviation = withDeadline(VerseTiming.deadline) { () async -> String? in
                await BibleService.abbreviation(for: textLang)
            }
            let (outcome, loadedLabel, loadedAbbreviation) = await (text, label, abbreviation)
            slowTimer.cancel()

            guard !Task.isCancelled, self.generation == gen else { return }
            self.isPreparing = false
            self.isSlow = false

            switch outcome {
            case .text(let chapterText):
                let abbr = loadedAbbreviation ?? LicensedVerseLoader.knownAbbreviation(BibleService.versionId(for: textLang))
                // localizedLabel falls back to the raw USFM label ("ROM 8") on failure; treat that as missing.
                let refLabel: String = if let l = loadedLabel, !l.isEmpty, l != ref.usfmLabel { l } else { ref.label(in: textLang) }
                self.nowReading = abbr.map { "\(refLabel) · \($0)" } ?? refLabel
                self.speak(chapterText, textLang: textLang, uiLang: lang)
            case .notPermitted:
                self.currentRef = nil
                self.unavailableMessage = VerseActionStrings.t(.notPermitted, lang)
            case .unavailable, .timedOut:
                self.currentRef = nil
                self.unavailableMessage = ShellStrings.failure(lang)
            }
        }
    }

    /// Stops at once and clears any message. Safe to call when nothing is playing.
    func stop() {
        generation += 1
        loadTask?.cancel()
        loadTask = nil
        currentUtterance = nil
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isPreparing = false
        isSlow = false
        currentRef = nil
        nowReading = nil
        unavailableMessage = nil
        deactivateSession()
    }

    // MARK: Speaking

    private func speak(_ text: String, textLang: AppLang, uiLang: AppLang) {
        guard let voice = AVSpeechSynthesisVoice(language: Self.voiceLanguage(textLang)) else {
            currentRef = nil
            nowReading = nil
            unavailableMessage = LibraryActionStrings.t(.noVoice, uiLang, Self.languageName(textLang, in: uiLang))
            return
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            sessionActive = true
        } catch {
            // Speech still plays through the default session; it just will not keep going in silent mode.
            sessionActive = false
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        currentUtterance = utterance
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    private func utteranceEnded(_ id: ObjectIdentifier) {
        guard let currentUtterance, ObjectIdentifier(currentUtterance) == id else { return }   // an old, replaced utterance
        self.currentUtterance = nil
        isSpeaking = false
        currentRef = nil
        nowReading = nil
        deactivateSession()
    }

    private func deactivateSession() {
        guard sessionActive else { return }
        sessionActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Malay text is BSB (English), so it is read with an English voice.
    private static func voiceLanguage(_ lang: AppLang) -> String {
        switch lang {
        case .en, .ms: "en-US"
        case .zhHans: "zh-CN"
        case .ta: "ta-IN"
        }
    }

    /// "Tamil" for an English reader, "泰米尔语" for a Chinese reader.
    private static func languageName(_ lang: AppLang, in uiLang: AppLang) -> String {
        uiLang.locale.localizedString(forIdentifier: lang.rawValue) ?? lang.englishName
    }
}

extension ListenController: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.utteranceEnded(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.utteranceEnded(id) }
    }
}

// MARK: - Toolbar button

/// Reader toolbar button: speaker.wave.2 to listen, stop.circle while this chapter is being read.
struct ListenButton: View {
    private let chapter: PassageRef
    private let lang: AppLang

    init(chapter: PassageRef, lang: AppLang) {
        self.chapter = chapter
        self.lang = lang
    }

    private var controller: ListenController { .shared }
    private var isPlayingThisChapter: Bool {
        controller.isActive && controller.currentRef == chapter.chapterOnly
    }

    var body: some View {
        Button {
            if isPlayingThisChapter {
                controller.stop()
            } else {
                controller.play(chapter: chapter, lang: lang)
            }
        } label: {
            Label(VerseActionStrings.t(isPlayingThisChapter ? .stopListening : .listen, lang),
                  systemImage: isPlayingThisChapter ? "stop.circle" : "speaker.wave.2")
                .labelStyle(.iconOnly)
                .contentTransition(.symbolEffect(.replace))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }
}

// MARK: - Bottom bar

/// Bottom inset while reading: "Reading Romans 8 · BSB", "Device voice · not a recorded Bible", stop.
/// Shows a message with a close button when there is no voice or the chapter could not load.
struct ListenBar: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages

    init() {}

    private var controller: ListenController { .shared }
    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        VStack(spacing: 0) {
            if controller.isActive {
                activeBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if let message = controller.unavailableMessage {
                messageBar(message)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.25), value: controller.isActive)
        .animation(.snappy(duration: 0.25), value: controller.unavailableMessage)
        .onChange(of: router.dismissTransientSheets) { _, _ in
            controller.stop()
        }
    }

    private var activeBar: some View {
        HStack(spacing: 12) {
            if controller.isPreparing {
                ProgressView()
                    .frame(width: 28)
            } else {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.body)
                    .foregroundStyle(ValleyTheme.accent)
                    .symbolEffect(.variableColor.iterative, isActive: controller.isSpeaking)
                    .frame(width: 28)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(VerseActionStrings.t(.deviceVoice, lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            Button {
                controller.stop()
            } label: {
                Label(VerseActionStrings.t(.stopListening, lang), systemImage: "stop.fill")
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(ValleyTheme.chipFill, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .modifier(BarChrome())
    }

    private var headline: String {
        if controller.isPreparing {
            return controller.isSlow ? ShellStrings.t(.stillWorking, lang) : ShellStrings.t(.loading, lang)
        }
        return LibraryActionStrings.t(.listening, lang, controller.nowReading ?? "")
    }

    private func messageBar(_ message: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.slash")
                .foregroundStyle(.secondary)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                controller.stop()
            } label: {
                Label(ShellStrings.t(.close, lang), systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .modifier(BarChrome())
    }
}

private struct BarChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .padding(.vertical, 8)
            .frame(minHeight: ValleyTheme.actionTileHeight)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
            .padding(.horizontal, ValleyTheme.margin)
            .padding(.bottom, 8)
    }
}

#Preview {
    NavigationStack {
        Color.clear
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ListenButton(chapter: PassageRef(bookId: "ROM", chapter: 8, verseStart: nil, verseEnd: nil), lang: .en)
                }
            }
            .safeAreaInset(edge: .bottom) { ListenBar() }
    }
    .environment(AppRouter())
    .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard))
}
