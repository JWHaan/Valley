#if DEBUG
import SwiftUI
import UIKit
import YouVersionPlatform

// MARK: - ProbeView (DEBUG only)
//
// On-device probes for the evidence pack (PLAN §10, task T1). Reached from the hidden demo sheet
// (DemoPersonaSheet > Probes). The whole file is compiled only in DEBUG builds.
//
// Operator copy is English on purpose: this screen is a debug tool for the team, never shown to
// readers (PLAN W1-8 allows a Debug-only English label). It lives in `ProbeCopy` below instead of a
// localized strings table, so there is no `Text("literal")` here either.
//
// Privacy: results hold timings, counts, references, version ids and language tags only. They never
// hold keys, URLs, Scripture text, comment text or translated text, and nothing here prints.
//
// Every network wait goes through `withDeadline` (PLAN 2.3) directly, or through `VerseText`
// (PLAN 2.4), which applies `VerseTiming.deadline` itself.

struct ProbeView: View {
    /// Title for the link in DemoPersonaSheet.
    static let linkTitle = ProbeCopy.title

    @Environment(GroupStore.self) private var groupStore
    @State private var runner = ProbeRunner()
    @AppStorage("valley.debug.probe.networkLabel") private var networkLabel = ""
    @AppStorage("valley.debug.probe.coldP3") private var coldP3 = true
    /// nil = not run yet this visit.
    @State private var selfChecks: [SelfCheckSuite]?
    @State private var isCheckingSelf = false

    private var trimmedLabel: String {
        networkLabel.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canRun: Bool { !trimmedLabel.isEmpty && !runner.isBusy }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                setupCard
                runAllCard
                ForEach(ProbeKind.allCases) { kind in
                    ProbeCard(kind: kind, runner: runner, canRun: canRun) {
                        start([kind])
                    }
                }
                exportCard
                selfCheckCard
            }
            .padding(.horizontal, ValleyTheme.margin)
            .padding(.vertical, 16)
        }
        .background(ValleyTheme.canvas)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(ProbeCopy.title)
        .navigationBarTitleDisplayMode(.inline)
        // A probe never keeps running behind a closed screen.
        .onDisappear { runner.cancel() }
    }

    // MARK: Cards

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ProbeCopy.setupHeading)
                .font(.headline)
            VStack(alignment: .leading, spacing: 6) {
                Text(ProbeCopy.networkLabel)
                    .font(.subheadline.weight(.semibold))
                TextField(ProbeCopy.networkLabel, text: $networkLabel, prompt: Text(ProbeCopy.networkPrompt))
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .disabled(runner.isBusy)
                    .accessibilityLabel(ProbeCopy.networkLabel)
                if trimmedLabel.isEmpty {
                    Text(ProbeCopy.networkRequired)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
            Toggle(isOn: $coldP3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ProbeCopy.coldToggle)
                        .font(.subheadline)
                    Text(ProbeCopy.coldToggleHint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(runner.isBusy)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: ProbeCopy.deviceLine, ProbeDevice.model, ProbeDevice.osVersion))
                Text(String(format: ProbeCopy.backendLine,
                            GroupBackends.current.isLive ? ProbeCopy.backendLive : ProbeCopy.backendLocal))
                Text(ProbeCopy.honestyLine)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ValleyTheme.margin)
        .valleyCard()
    }

    private var runAllCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ProbeCopy.runAllHint)
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button {
                    start(ProbeKind.allCases)
                } label: {
                    Label(ProbeCopy.runAll, systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canRun)

                if runner.isBusy {
                    Button(role: .cancel) {
                        runner.cancel()
                    } label: {
                        Label(ProbeCopy.cancel, systemImage: "stop.fill")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ValleyTheme.margin)
        .valleyCard()
    }

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ProbeCopy.exportHeading)
                .font(.headline)
            if let url = runner.fileURL {
                Text(String(format: ProbeCopy.savedLine, runner.savedCount, url.lastPathComponent))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ShareLink(item: url) {
                    Label(ProbeCopy.export, systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
            } else {
                Text(ProbeCopy.nothingSaved)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let error = runner.saveError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                Button {
                    runner.retrySave()
                } label: {
                    Label(ProbeCopy.retrySave, systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ValleyTheme.margin)
        .valleyCard()
    }

    /// The rules the demo leans on, checked in code on this phone: no network, nothing saved.
    private var selfCheckCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ProbeCopy.selfCheckHeading)
                .font(.headline)
            Text(ProbeCopy.selfCheckHint)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button {
                isCheckingSelf = true
                Task {
                    selfChecks = await SelfCheckSuite.runAll()
                    isCheckingSelf = false
                }
            } label: {
                Label(ProbeCopy.selfCheckRun, systemImage: "checklist")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(isCheckingSelf)
            .accessibilityIdentifier("probe.selfChecks.run")

            if let selfChecks {
                let failed = selfChecks.reduce(0) { $0 + $1.check.failures.count }
                let total = selfChecks.reduce(0) { $0 + $1.check.total }
                Text(String(format: ProbeCopy.selfCheckTotal, total - failed, total))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(failed == 0 ? .green : .red)
                    .accessibilityIdentifier("probe.selfChecks.total")
                ForEach(selfChecks) { suite in
                    VStack(alignment: .leading, spacing: 4) {
                        Label {
                            Text(String(format: ProbeCopy.selfCheckSuite, suite.name, suite.check.passed, suite.check.total))
                        } icon: {
                            Image(systemName: suite.check.allPassed ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                .foregroundStyle(suite.check.allPassed ? .green : .red)
                        }
                        .font(.subheadline)
                        ForEach(Array(suite.check.failures.enumerated()), id: \.offset) { _, failure in
                            Text(failure)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ValleyTheme.margin)
        .valleyCard()
    }

    // MARK: Start

    private func start(_ kinds: [ProbeKind]) {
        guard canRun else { return }
        let context = ProbeContext(
            device: ProbeDevice.model,
            osVersion: ProbeDevice.osVersion,
            network: trimmedLabel,
            coldP3: coldP3,
            zhTexts: zhCommentTexts(),
            zhCommentsAvailable: groupStore.comments.filter { $0.lang == .zhHans }.count,
            backendIsLive: GroupBackends.current.isLive
        )
        runner.start(kinds, context: context)
    }

    /// Up to 10 distinct Chinese texts from the group's comments (P4b). Read here, never logged.
    private func zhCommentTexts() -> [String] {
        var seen = Set<String>()
        var texts: [String] = []
        for comment in groupStore.comments where comment.lang == .zhHans {
            let text = comment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, seen.insert(text).inserted else { continue }
            texts.append(text)
            if texts.count == 10 { break }
        }
        return texts
    }
}

// MARK: - Self-checks

/// One named group of checks, run on demand from the Self-checks card. This stands in for unit
/// tests until the project has a test target (that needs a project file change).
private struct SelfCheckSuite: Identifiable {
    let name: String
    let check: SelfCheck
    var id: String { name }

    @MainActor
    static func runAll() async -> [SelfCheckSuite] {
        func suite(_ name: String, _ body: (inout SelfCheck) -> Void) -> SelfCheckSuite {
            var check = SelfCheck()
            body(&check)
            return SelfCheckSuite(name: name, check: check)
        }
        return [
            suite("Language tile (dignity + honesty)") { TranslateTarget.selfTest(into: &$0) },
            suite("Plan names (Juan, María)") { PlanNames.selfTest(into: &$0) },
            suite("Copyright line") { copyrightChecks(&$0) },
            suite("Translation clean-up") { cleanUpChecks(&$0) },
            suite("Activity summary") { ActivitySummary.selfTest(into: &$0) },
            suite("Group rhythm") { GroupRhythm.selfTest(into: &$0) },
            SelfCheckSuite(name: "Server queue", check: await gateChecks()),
        ]
    }

    private static func copyrightChecks(_ check: inout SelfCheck) {
        let csbs = "CHINESE STANDARD BIBLE©\nCopyright © 2005, 2008, 2011 by Global Bible Initiative\nAll rights reserved."
        check.expectEqual(BibleService.copyrightLine(from: csbs),
                          "Copyright © 2005, 2008, 2011 by Global Bible Initiative", "notice line wins")
        check.expectEqual(BibleService.copyrightLine(from: "\n  Holy Bible  \nTEXT ©2019 Publisher\n"),
                          "TEXT ©2019 Publisher", "then the © line")
        check.expectEqual(BibleService.copyrightLine(from: "\nPublic domain.\nSecond line"), "Public domain.", "then the first line")
        check.expect(BibleService.copyrightLine(from: " \n \n") == nil, "blank gives nil")
    }

    private static func cleanUpChecks(_ check: inout SelfCheck) {
        check.expectEqual(ContentTranslator.simplified("一樣去愛"), "一样去爱", "Traditional to Simplified")
        check.expectEqual(ContentTranslator.simplified("藉着祂的爱"), "藉着祂的爱", "藉 kept")
        check.expectEqual(ContentTranslator.withoutGlosses("神（God）的爱", from: "God is love"), "神的爱", "gloss dropped")
        check.expectEqual(ContentTranslator.withoutGlosses("神（Abba）的爱", from: "God is love"), "神（Abba）的爱",
                          "other brackets kept")
        check.expect(ContentTranslator.isWritten("யோவான் எழுதுகிறார்", inScriptOf: .ta), "Tamil is Tamil")
        check.expect(!ContentTranslator.isWritten("நேசித்த다는", inScriptOf: .ta), "Korean drift caught")
        check.expect(ContentTranslator.isWritten("神就是爱。BSB 1 John 4:8", inScriptOf: .zhHans), "references allowed")
    }

    /// The study aid steps ahead of plan requests in the shared queue.
    @MainActor
    private static func gateChecks() async -> SelfCheck {
        final class Flag { var on = false }
        var check = SelfCheck()
        let gate = ServerGate(limit: 2)
        let started = Flag()
        await gate.acquire(for: .ta)                     // a plan request is out
        gate.beginPriority()                             // a reader asks for a verse
        let plan = Task { @MainActor in
            await gate.acquire(for: .ms)
            started.on = true
            gate.release()
        }
        for _ in 0..<5 { await Task.yield() }
        check.expect(!started.on, "no plan request starts while the study aid is out")
        gate.endPriority()
        await plan.value
        check.expect(started.on, "plan requests resume after it")
        gate.release()
        return check
    }
}

// MARK: - Probe card

private struct ProbeCard: View {
    let kind: ProbeKind
    let runner: ProbeRunner
    let canRun: Bool
    let onRun: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(kind.title)
                    .font(.headline)
                Spacer(minLength: 8)
                Button(action: onRun) {
                    Text(ProbeCopy.run)
                }
                .buttonStyle(.bordered)
                .disabled(!canRun)
                .accessibilityLabel(String(format: ProbeCopy.runAccessibility, kind.title))
            }
            Text(kind.summary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            status
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ValleyTheme.margin)
        .valleyCard()
    }

    @ViewBuilder private var status: some View {
        if runner.running == kind {
            HStack(spacing: 10) {
                ProgressView()
                VStack(alignment: .leading, spacing: 2) {
                    Text(runner.progressTotal > 0
                         ? String(format: ProbeCopy.progress, runner.progressDone, runner.progressTotal)
                         : ProbeCopy.preparing)
                        .font(.subheadline.monospacedDigit())
                    if let note = runner.progressNote {
                        Text(note)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        } else if runner.queued.contains(kind) {
            Text(ProbeCopy.queued)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            if let message = runner.messages[kind] {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
            if let result = runner.results[kind] {
                ProbeStatsGrid(result: result)
                DisclosureGroup(ProbeCopy.details) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(String(format: ProbeCopy.conditions,
                                    result.device, result.osVersion, result.network,
                                    result.startedAt.formatted(date: .abbreviated, time: .standard)))
                        ForEach(Array(result.notes.enumerated()), id: \.offset) { _, note in
                            Text(note)
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                }
                .font(.subheadline)
            } else if runner.messages[kind] == nil {
                Text(ProbeCopy.notRun)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ProbeStatsGrid: View {
    let result: ProbeResult

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
            GridRow {
                cell(ProbeCopy.statN, "\(result.n)")
                cell(ProbeCopy.statMedian, ms(result.medianMs))
                cell(ProbeCopy.statP90, ms(result.p90Ms))
            }
            GridRow {
                cell(ProbeCopy.statMax, ms(result.maxMs))
                cell(ProbeCopy.statFailures, "\(result.failures)")
                cell(ProbeCopy.statTimeouts, "\(result.timeouts)")
            }
        }
    }

    private func ms(_ value: Int?) -> String {
        value.map { String(format: ProbeCopy.msValue, $0) } ?? ProbeCopy.noValue
    }

    private func cell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Probe kinds

private enum ProbeKind: String, CaseIterable, Identifiable, Sendable {
    case p1, p2, p3, p4, p4b, deadlineDrill, cancelDrill

    var id: String { rawValue }

    /// The `probe` field written to the JSON file.
    var code: String {
        switch self {
        case .p1: "P1-coverage"
        case .p2: "P2-alignment"
        case .p3: "P3-licensed-verse-latency"
        case .p4: "P4-study-aid-en-ms"
        case .p4b: "P4b-translate-zh-en"
        case .deadlineDrill: "P4-deadline-drill"
        case .cancelDrill: "P4-cancel-drill"
        }
    }

    var title: String {
        switch self {
        case .p1: "P1 · Coverage"
        case .p2: "P2 · Verse alignment"
        case .p3: "P3 · Licensed verse latency (N = 30)"
        case .p4: "P4 · Study aid en → ms (N = 20)"
        case .p4b: "P4b · Translate zh → en (N ≤ 10)"
        case .deadlineDrill: "Deadline drill (0.5 s)"
        case .cancelDrill: "Cancel drill"
        }
    }

    var summary: String {
        switch self {
        case .p1:
            "Permitted versions per language tag for this app key, whether Valley's chosen version is among them, and hasNativeVersion. Also tries \"zh-Hans\" to settle apiLanguageTag."
        case .p2:
            "Verse count of every plan chapter in each licensed version Valley uses. Lists chapters whose counts differ, and passages that ask for a verse a version lacks."
        case .p3:
            "VerseText.plain in CSBS (zh-Hans) for 30 distinct plan verses, spread across chapters. Refs already used this launch are skipped (VerseText caches per launch)."
        case .p4:
            "TranslationService.translate of 20 distinct BSB verse texts en → ms, each inside withDeadline(10 s). Counts nil, [:] and timeouts separately."
        case .p4b:
            "zh-Hans → en translation of up to 10 distinct Chinese group comments, each inside withDeadline(10 s). Records the actual N."
        case .deadlineDrill:
            "One real translate call with a 0.5 s deadline. It must come back nil, which proves the failed state is reachable."
        case .cancelDrill:
            "Starts a 10 s withDeadline translate in a Task and cancels it after 0.2 s. It must return in under 1 s."
        }
    }
}

// MARK: - Result

private struct ProbeResult: Codable, Sendable {
    let probe: String
    /// Attempts made (successful samples + failures + timeouts).
    let n: Int
    let device: String
    let osVersion: String
    /// Free text the operator typed, e.g. "venue Wi-Fi".
    let network: String
    let startedAt: Date
    let finishedAt: Date
    /// Latency of each successful attempt, in order.
    let samplesMs: [Int]
    let failures: Int
    let timeouts: Int
    let notes: [String]
    /// Over `samplesMs` (successful attempts only). Nil when there are none.
    let medianMs: Int?
    let p90Ms: Int?
    let maxMs: Int?

    init(kind: ProbeKind, context: ProbeContext, startedAt: Date,
         samplesMs: [Int], failures: Int, timeouts: Int, notes: [String]) {
        probe = kind.code
        n = samplesMs.count + failures + timeouts
        device = context.device
        osVersion = context.osVersion
        network = context.network
        self.startedAt = startedAt
        finishedAt = .now
        self.samplesMs = samplesMs
        self.failures = failures
        self.timeouts = timeouts
        self.notes = notes
        medianMs = ProbeStats.median(samplesMs)
        p90Ms = ProbeStats.p90(samplesMs)
        maxMs = samplesMs.max()
    }
}

private struct ProbeContext: Sendable {
    let device: String
    let osVersion: String
    let network: String
    let coldP3: Bool
    let zhTexts: [String]
    let zhCommentsAvailable: Int
    let backendIsLive: Bool

    var backendNote: String {
        backendIsLive
            ? "translate backend: live Supabase Edge Function"
            : "translate backend: LocalDemoBackend (returns [:] for every call; no live translator configured)"
    }
}

// MARK: - Runner

@MainActor @Observable
private final class ProbeRunner {
    private(set) var isBusy = false
    private(set) var running: ProbeKind?
    private(set) var queued: [ProbeKind] = []
    private(set) var progressDone = 0
    private(set) var progressTotal = 0
    private(set) var progressNote: String?
    private(set) var results: [ProbeKind: ProbeResult] = [:]
    private(set) var messages: [ProbeKind: String] = [:]
    private(set) var fileURL: URL?
    private(set) var savedCount = 0
    private(set) var saveError: String?

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var unsaved: [ProbeResult] = []
    /// VerseText caches text per launch, so P3 never reuses a ref it already timed.
    @ObservationIgnored private var usedP3Refs: Set<String> = []
    private let sessionStamp: String = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd-HHmm"
        return formatter.string(from: .now)
    }()

    func start(_ kinds: [ProbeKind], context: ProbeContext) {
        guard !isBusy, !kinds.isEmpty else { return }
        isBusy = true
        queued = kinds
        for kind in kinds { messages[kind] = nil }
        task = Task { @MainActor in
            for kind in kinds {
                if Task.isCancelled { break }
                queued.removeAll { $0 == kind }
                await run(kind, context: context)
            }
            for kind in queued { messages[kind] = ProbeCopy.cancelled }
            queued = []
            running = nil
            progressNote = nil
            isBusy = false
            task = nil
        }
    }

    func cancel() {
        task?.cancel()
    }

    func retrySave() {
        let pending = unsaved
        unsaved = []
        saveError = nil
        for result in pending { save(result) }
    }

    private func run(_ kind: ProbeKind, context: ProbeContext) async {
        running = kind
        progressDone = 0
        progressTotal = 0
        progressNote = nil
        let startedAt = Date.now

        let result: ProbeResult?
        switch kind {
        case .p1: result = await runP1(context, startedAt)
        case .p2: result = await runP2(context, startedAt)
        case .p3: result = await runP3(context, startedAt)
        case .p4: result = await runP4(context, startedAt)
        case .p4b: result = await runP4b(context, startedAt)
        case .deadlineDrill: result = await runDeadlineDrill(context, startedAt)
        case .cancelDrill: result = await runCancelDrill(context, startedAt)
        }

        running = nil
        progressNote = nil
        if let result, !Task.isCancelled {
            results[kind] = result
            save(result)
        } else {
            // Partial runs are discarded so a half-finished probe can never be quoted.
            messages[kind] = ProbeCopy.cancelled
        }
    }

    // MARK: P1 coverage

    private func runP1(_ context: ProbeContext, _ startedAt: Date) async -> ProbeResult? {
        struct Item { let label: String; let tag: String?; let lang: AppLang? }
        var items: [Item] = []
        for lang in AppLang.allCases {
            items.append(Item(label: lang.rawValue, tag: lang.apiLanguageTag, lang: lang))
            if lang == .zhHans, lang.apiLanguageTag != "zh-Hans" {
                items.append(Item(label: "zh-Hans (alternative tag)", tag: "zh-Hans", lang: lang))
            }
        }
        items.append(Item(label: "all languages", tag: nil, lang: nil))
        progressTotal = items.count

        var samples: [Int] = []
        var failures = 0
        var timeouts = 0
        var notes: [String] = []
        var zhTagsWithVersions: [String] = []

        for item in items {
            let tagText = item.tag.map { "\"\($0)\"" } ?? "(none)"
            let t0 = ContinuousClock.now
            let fetched = await ProbeCalls.permittedVersions(tag: item.tag)
            if Task.isCancelled { return nil }
            let elapsed = elapsedMs(since: t0)

            switch fetched {
            case .ok(let ids, let tags)?:
                samples.append(elapsed)
                var line = "\(item.label): tag \(tagText) -> \(ids.count) permitted versions (\(elapsed) ms)"
                if let lang = item.lang {
                    let chosen = BibleService.versionId(for: lang)
                    line += "; Valley's version \(chosen) \(ids.contains(chosen) ? "is" : "is NOT") in the list"
                    line += "; hasNativeVersion=\(BibleService.hasNativeVersion(for: lang))"
                    if lang == .zhHans, !ids.isEmpty { zhTagsWithVersions.append(tagText) }
                }
                if !tags.isEmpty {
                    let shown = tags.prefix(12).joined(separator: ", ")
                    let more = tags.count > 12 ? " (+\(tags.count - 12) more)" : ""
                    line += "; language tags returned: \(shown)\(more)"
                }
                notes.append(line)
            case .notPermitted?:
                failures += 1
                notes.append("\(item.label): tag \(tagText) -> notPermitted (\(elapsed) ms)")
            case .failed?:
                failures += 1
                notes.append("\(item.label): tag \(tagText) -> failed (\(elapsed) ms)")
            case nil:
                timeouts += 1
                notes.append("\(item.label): tag \(tagText) -> timed out at \(Int(VerseTiming.deadline)) s")
            }
            progressDone += 1
        }

        if zhTagsWithVersions.isEmpty {
            notes.append("zh-Hans: no tag tried returned versions")
        } else {
            notes.append("zh-Hans: versions returned for tag(s) \(zhTagsWithVersions.joined(separator: " and ")); apiLanguageTag is currently \"\(AppLang.zhHans.apiLanguageTag)\"")
        }
        notes.append("Samples are the latency of each successful list call.")
        return ProbeResult(kind: .p1, context: context, startedAt: startedAt,
                           samplesMs: samples, failures: failures, timeouts: timeouts, notes: notes)
    }

    // MARK: P2 alignment

    private func runP2(_ context: ProbeContext, _ startedAt: Date) async -> ProbeResult? {
        let chapters = ProbePools.chapters()
        let langs = ProbePools.licensedLanguages()
        progressTotal = chapters.count * langs.count

        var samples: [Int] = []
        var failures = 0
        var timeouts = 0
        var counts: [String: [AppLang: Int]] = [:]

        for chapter in chapters {
            for lang in langs {
                progressNote = "\(chapter.label) · \(lang.rawValue)"
                let t0 = ContinuousClock.now
                let fetched = await ProbeCalls.verseCount(bookId: chapter.bookId, chapter: chapter.chapter, lang: lang)
                if Task.isCancelled { return nil }
                let elapsed = elapsedMs(since: t0)
                switch fetched {
                case .count(let value)?:
                    samples.append(elapsed)
                    counts[chapter.label, default: [:]][lang] = value
                case .missing?:
                    failures += 1
                case nil:
                    timeouts += 1
                }
                progressDone += 1
            }
        }

        var compared = 0
        var mismatches: [String] = []
        var overflows: [String] = []
        var incomplete: [String] = []
        for chapter in chapters {
            let row = counts[chapter.label] ?? [:]
            if row.count == langs.count { compared += 1 } else { incomplete.append(chapter.label) }
            let present = langs.compactMap { lang in row[lang].map { (lang, $0) } }
            if Set(present.map { $0.1 }).count > 1 {
                mismatches.append("\(chapter.label): " + present.map { "\($0.0.rawValue) \($0.1)" }.joined(separator: ", "))
            }
            for (lang, count) in present where chapter.maxVerse > count {
                overflows.append("\(chapter.label): a plan passage needs verse \(chapter.maxVerse), \(lang.rawValue) has \(count)")
            }
        }

        var notes: [String] = []
        let versionList = langs.map { "\($0.rawValue) \(BibleService.versionId(for: $0))" }.joined(separator: ", ")
        notes.append("\(chapters.count) plan chapters × \(langs.count) versions (\(versionList))")
        notes.append("\(compared) of \(chapters.count) chapters returned a verse count in every version")
        notes.append("Verse-count mismatches: \(mismatches.count)")
        notes.append(contentsOf: mismatches)
        notes.append("Passages beyond a version's last verse: \(overflows.count)")
        notes.append(contentsOf: overflows)
        if !incomplete.isEmpty {
            notes.append("Chapters missing a count in at least one version: \(incomplete.joined(separator: ", "))")
        }
        notes.append("The first call per version includes downloading its book index; later calls use the SDK's version cache.")
        return ProbeResult(kind: .p2, context: context, startedAt: startedAt,
                           samplesMs: samples, failures: failures, timeouts: timeouts, notes: notes)
    }

    // MARK: P3 licensed verse latency

    private func runP3(_ context: ProbeContext, _ startedAt: Date) async -> ProbeResult? {
        let target = 30
        let lang = AppLang.zhHans
        let versionId = BibleService.versionId(for: lang)
        let refs = Array(ProbePools.verseRefs().filter { !usedP3Refs.contains($0.id) }.prefix(target))
        progressTotal = refs.count

        var notes: [String] = ["Version \(versionId) (\(lang.rawValue)) via VerseText.plain"]
        guard !refs.isEmpty else {
            notes.append("No unused plan verses left in this launch (VerseText caches per launch). Relaunch the app to run P3 again.")
            return ProbeResult(kind: .p3, context: context, startedAt: startedAt,
                               samplesMs: [], failures: 0, timeouts: 0, notes: notes)
        }
        if refs.count < target {
            notes.append("Requested N = \(target); only \(refs.count) unused plan verses were left this launch")
        }

        if context.coldP3 {
            progressNote = ProbeCopy.clearingCache
            // Local cache operation (memory + disk), not a network call.
            await BibleChapterRepository.shared.removeVersion(withId: versionId)
            if Task.isCancelled { return nil }
            notes.append("SDK chapter cache for version \(versionId) cleared before the run (cold)")
        } else {
            notes.append("SDK chapter cache not cleared: chapters read earlier may load from disk (warm)")
        }
        progressNote = nil

        var samples: [Int] = []
        var failures = 0
        var timeouts = 0
        var notPermitted = 0
        var loadedChapters = Set<String>()
        var firstInChapter: [Int] = []

        for ref in refs {
            usedP3Refs.insert(ref.id)
            progressNote = ref.usfmLabel
            let t0 = ContinuousClock.now
            let outcome = await VerseText.plain(ref, lang: lang)
            if Task.isCancelled { return nil }
            let elapsed = elapsedMs(since: t0)
            switch outcome {
            case .text:
                samples.append(elapsed)
                if loadedChapters.insert("\(ref.bookId).\(ref.chapter)").inserted {
                    firstInChapter.append(elapsed)
                }
            case .notPermitted:
                failures += 1
                notPermitted += 1
            case .unavailable:
                failures += 1
            case .timedOut:
                timeouts += 1
            }
            progressDone += 1
        }

        notes.append("Refs: \(refs.map(\.usfmLabel).joined(separator: ", "))")
        notes.append("\(firstInChapter.count) samples were the first verse loaded from their chapter in this run; median \(ProbeStats.median(firstInChapter).map { "\($0) ms" } ?? "n/a")")
        notes.append("Other samples reuse a chapter already loaded in this run (SDK memory cache)")
        if notPermitted > 0 { notes.append("notPermitted: \(notPermitted) (counted in failures)") }
        return ProbeResult(kind: .p3, context: context, startedAt: startedAt,
                           samplesMs: samples, failures: failures, timeouts: timeouts, notes: notes)
    }

    // MARK: P4 study aid en -> ms

    private func runP4(_ context: ProbeContext, _ startedAt: Date) async -> ProbeResult? {
        let target = 20
        var notes: [String] = [context.backendNote]

        // 1. Source texts: distinct BSB verse texts through VerseText (bounded per call).
        progressNote = ProbeCopy.fetchingSource
        var texts: [String] = []
        var fetchFailures = 0
        var consecutiveFailures = 0
        for ref in ProbePools.verseRefs() {
            if texts.count == target || consecutiveFailures >= 3 { break }
            let outcome = await VerseText.plain(ref, lang: .en)
            if Task.isCancelled { return nil }
            if case .text(let text) = outcome {
                consecutiveFailures = 0
                if !texts.contains(text) { texts.append(text) }
            } else {
                fetchFailures += 1
                consecutiveFailures += 1
            }
        }
        progressNote = nil
        notes.append("Source: \(texts.count) distinct BSB (en) verse texts from plan passages via VerseText; \(fetchFailures) source fetches failed (not counted below)")
        guard !texts.isEmpty else {
            notes.append("No source text could be fetched, so nothing was translated (offline?)")
            return ProbeResult(kind: .p4, context: context, startedAt: startedAt,
                               samplesMs: [], failures: 0, timeouts: 0, notes: notes)
        }
        if texts.count < target { notes.append("Requested N = \(target); ran \(texts.count)") }

        // 2. Translate each one.
        let tally = await translateAll(texts, from: .en, to: .ms)
        guard let tally else { return nil }
        notes.append(contentsOf: tally.notes)
        notes.append("Output quality is not measured here; the translate prompt was written for group reflections, not Scripture.")
        return ProbeResult(kind: .p4, context: context, startedAt: startedAt,
                           samplesMs: tally.samples, failures: tally.failures, timeouts: tally.timeouts, notes: notes)
    }

    // MARK: P4b zh -> en

    private func runP4b(_ context: ProbeContext, _ startedAt: Date) async -> ProbeResult? {
        let target = 10
        var notes: [String] = [context.backendNote]
        notes.append("Source: \(context.zhTexts.count) distinct Chinese texts from GroupStore.comments (\(context.zhCommentsAvailable) zh-Hans comments loaded); texts are not logged")
        if context.zhTexts.count < target {
            notes.append("Requested N = \(target); only \(context.zhTexts.count) distinct Chinese comments were available")
        }
        guard !context.zhTexts.isEmpty else {
            notes.append("No Chinese comments are loaded (open Home > Community first, or check the group backend)")
            return ProbeResult(kind: .p4b, context: context, startedAt: startedAt,
                               samplesMs: [], failures: 0, timeouts: 0, notes: notes)
        }
        let tally = await translateAll(context.zhTexts, from: .zhHans, to: .en)
        guard let tally else { return nil }
        notes.append(contentsOf: tally.notes)
        return ProbeResult(kind: .p4b, context: context, startedAt: startedAt,
                           samplesMs: tally.samples, failures: tally.failures, timeouts: tally.timeouts, notes: notes)
    }

    private struct TranslateTally {
        var samples: [Int] = []
        var failures = 0
        var timeouts = 0
        var notes: [String] = []
    }

    /// Nil when cancelled.
    private func translateAll(_ texts: [String], from source: AppLang, to target: AppLang) async -> TranslateTally? {
        progressDone = 0
        progressTotal = texts.count
        var tally = TranslateTally()
        var nilCount = 0
        var emptyCount = 0
        var missingCount = 0
        var slowestAny = 0

        for text in texts {
            let t0 = ContinuousClock.now
            let call = await ProbeCalls.translate(text, from: source, to: target, deadline: VerseTiming.deadline)
            if Task.isCancelled { return nil }
            let elapsed = elapsedMs(since: t0)
            slowestAny = max(slowestAny, elapsed)
            switch call {
            case .translated?:
                tally.samples.append(elapsed)
            case .failed?:
                tally.failures += 1
                nilCount += 1
            case .empty?:
                tally.failures += 1
                emptyCount += 1
            case .missingTarget?:
                tally.failures += 1
                missingCount += 1
            case nil:
                tally.timeouts += 1
            }
            progressDone += 1
        }

        tally.notes.append("\(source.rawValue) -> \(target.rawValue), each call inside withDeadline(\(Int(VerseTiming.deadline)) s)")
        tally.notes.append("nil (call failed): \(nilCount); [:] (empty input / no target / local backend): \(emptyCount); reply without the \(target.rawValue) key: \(missingCount); timeouts: \(tally.timeouts)")
        let limit = Int(VerseTiming.deadline * 1000) + 500
        let allBounded = slowestAny <= limit
        tally.notes.append("Slowest call of any outcome: \(slowestAny) ms; every call ended within \(limit) ms: \(allBounded ? "yes" : "NO")")
        return tally
    }

    // MARK: Drills

    private func drillText() async -> (text: String, note: String)? {
        progressNote = ProbeCopy.fetchingSource
        let outcome = await VerseText.plain(PassageRef(bookId: "ROM", chapter: 8, verse: 28), lang: .en)
        progressNote = nil
        if Task.isCancelled { return nil }
        if case .text(let text) = outcome { return (text, "Input: ROM 8:28 in BSB") }
        return (ProbeCopy.drillFallbackText, "Input: a fixed English test sentence (ROM 8:28 did not load)")
    }

    private func runDeadlineDrill(_ context: ProbeContext, _ startedAt: Date) async -> ProbeResult? {
        guard let input = await drillText() else { return nil }
        progressTotal = 1
        let deadline = 0.5
        let t0 = ContinuousClock.now
        let call = await ProbeCalls.translate(input.text, from: .en, to: .ms, deadline: deadline)
        if Task.isCancelled { return nil }
        let elapsed = elapsedMs(since: t0)
        progressDone = 1

        var notes = [context.backendNote, input.note]
        switch call {
        case nil:
            notes.append("PASS: withDeadline(0.5 s) returned nil after \(elapsed) ms, so the failed state is reachable")
            return ProbeResult(kind: .deadlineDrill, context: context, startedAt: startedAt,
                               samplesMs: [], failures: 0, timeouts: 1, notes: notes + ["Timeout latency: \(elapsed) ms"])
        case let outcome?:
            notes.append("NOT PROVEN: the call finished (\(outcome.label)) in \(elapsed) ms, before the 0.5 s deadline. With the local backend this is expected; rerun on the live backend.")
            return ProbeResult(kind: .deadlineDrill, context: context, startedAt: startedAt,
                               samplesMs: outcome == .translated ? [elapsed] : [],
                               failures: outcome == .translated ? 0 : 1, timeouts: 0, notes: notes)
        }
    }

    private func runCancelDrill(_ context: ProbeContext, _ startedAt: Date) async -> ProbeResult? {
        guard let input = await drillText() else { return nil }
        progressTotal = 1
        let text = input.text
        let t0 = ContinuousClock.now
        let inner = Task { () -> ProbeCalls.TranslateCall? in
            await ProbeCalls.translate(text, from: .en, to: .ms, deadline: VerseTiming.deadline)
        }
        try? await Task.sleep(for: .milliseconds(200))
        inner.cancel()
        let call = await inner.value
        let elapsed = elapsedMs(since: t0)
        if Task.isCancelled { return nil }
        progressDone = 1

        var notes = [context.backendNote, input.note, "Cancelled the inner task after 200 ms"]
        let pass = call == nil && elapsed < 1000
        if pass {
            notes.append("PASS: returned nil \(elapsed) ms after start (under 1 s), so a cancelled view task never waits for the deadline")
        } else if let call {
            notes.append("NOT PROVEN: the call finished (\(call.label)) before the cancel landed; total \(elapsed) ms. With the local backend this is expected; rerun on the live backend.")
        } else {
            notes.append("FAIL: returned nil but took \(elapsed) ms (limit 1000 ms)")
        }
        return ProbeResult(kind: .cancelDrill, context: context, startedAt: startedAt,
                           samplesMs: [elapsed], failures: pass ? 0 : 1, timeouts: 0, notes: notes)
    }

    // MARK: Saving

    private func save(_ result: ProbeResult) {
        do {
            let directory = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                        appropriateFor: nil, create: true)
            let url = directory.appendingPathComponent("probes-\(sessionStamp).json")
            var all: [ProbeResult] = []
            if FileManager.default.fileExists(atPath: url.path) {
                // Append to what is there. If the file can't be read, throw rather than overwrite it.
                all = try ProbeCoding.decoder.decode([ProbeResult].self, from: Data(contentsOf: url))
            }
            all.append(result)
            try ProbeCoding.encoder.encode(all).write(to: url, options: .atomic)
            fileURL = url
            savedCount = all.count
            saveError = nil
        } catch {
            unsaved.append(result)
            saveError = String(format: ProbeCopy.saveFailed, unsaved.count, error.localizedDescription)
        }
    }
}

// MARK: - Network calls (each one inside withDeadline)

private enum ProbeCalls {
    enum ListFetch: Sendable {
        case ok(ids: [Int], tags: [String])
        case notPermitted
        case failed
    }

    /// Nil = deadline hit or cancelled.
    static func permittedVersions(tag: String?) async -> ListFetch? {
        await withDeadline(VerseTiming.deadline) { () async -> ListFetch? in
            do {
                let list = try await YouVersionAPI.Bible.permittedVersions(forLanguageTag: tag)
                let tags = Array(Set(list.compactMap(\.languageTag))).sorted()
                return .ok(ids: list.map(\.id), tags: tags)
            } catch YouVersionAPIError.notPermitted {
                return .notPermitted
            } catch {
                return .failed
            }
        }
    }

    enum CountFetch: Sendable {
        case count(Int)
        case missing
    }

    /// Nil = deadline hit or cancelled.
    static func verseCount(bookId: String, chapter: Int, lang: AppLang) async -> CountFetch? {
        await withDeadline(VerseTiming.deadline) { () async -> CountFetch? in
            if let count = await BibleService.verseCount(bookId: bookId, chapter: chapter, lang: lang) {
                return .count(count)
            }
            return .missing
        }
    }

    enum TranslateCall: Sendable, Equatable {
        case translated
        case empty          // [:]: empty input, no target, or the local demo backend
        case missingTarget  // a reply without the requested language key (or an empty string)
        case failed         // TranslationService returned nil

        var label: String {
            switch self {
            case .translated: "translated"
            case .empty: "[:]"
            case .missingTarget: "no target key"
            case .failed: "nil"
            }
        }
    }

    /// Nil = deadline hit or cancelled. The translated text is checked for presence only, never kept.
    static func translate(_ text: String, from source: AppLang, to target: AppLang, deadline: Double) async -> TranslateCall? {
        await withDeadline(deadline) { () async -> TranslateCall? in
            guard let result = await TranslationService.translate(text, from: source, to: [target]) else {
                return .failed
            }
            if result.isEmpty { return .empty }
            guard let output = result[target.rawValue],
                  !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .missingTarget
            }
            return .translated
        }
    }
}

// MARK: - Inputs from the plans

@MainActor
private enum ProbePools {
    struct Chapter: Sendable {
        let bookId: String
        let chapter: Int
        var maxVerse: Int
        var label: String { "\(bookId) \(chapter)" }
    }

    static func passages() -> [PassageRef] {
        PlanCatalog.all.flatMap { plan in
            plan.days.flatMap { day in [day.passage] + day.alsoRead }
        }
    }

    /// Distinct (book, chapter) pairs in plan order, with the highest verse a passage asks for.
    static func chapters() -> [Chapter] {
        var order: [String] = []
        var byKey: [String: Chapter] = [:]
        for ref in passages() {
            let key = "\(ref.bookId) \(ref.chapter)"
            let needed = ref.verseEnd ?? ref.verseStart ?? 0
            if var existing = byKey[key] {
                existing.maxVerse = max(existing.maxVerse, needed)
                byKey[key] = existing
            } else {
                order.append(key)
                byKey[key] = Chapter(bookId: ref.bookId, chapter: ref.chapter, maxVerse: needed)
            }
        }
        return order.compactMap { byKey[$0] }
    }

    /// Distinct single-verse refs from the plan passages, taken round-robin across chapters so the
    /// first N touch as many chapters as possible. Whole-chapter passages contribute verses 1-3.
    static func verseRefs() -> [PassageRef] {
        var order: [String] = []
        var buckets: [String: [PassageRef]] = [:]
        var seen = Set<String>()
        for passage in passages() {
            let start = passage.verseStart ?? 1
            let end = passage.verseStart == nil ? 3 : max(start, passage.verseEnd ?? start)
            let key = "\(passage.bookId).\(passage.chapter)"
            if buckets[key] == nil { order.append(key); buckets[key] = [] }
            for verse in start...min(end, start + 5) {
                let ref = PassageRef(bookId: passage.bookId, chapter: passage.chapter, verse: verse)
                if seen.insert(ref.id).inserted { buckets[key, default: []].append(ref) }
            }
        }
        var result: [PassageRef] = []
        var round = 0
        var added = true
        while added {
            added = false
            for key in order {
                if let bucket = buckets[key], round < bucket.count {
                    result.append(bucket[round])
                    added = true
                }
            }
            round += 1
        }
        return result
    }

    /// Languages Valley reads from a licensed version of their own, one per version id.
    static func licensedLanguages() -> [AppLang] {
        var seen = Set<Int>()
        return AppLang.allCases.filter { lang in
            BibleService.hasNativeVersion(for: lang) && seen.insert(BibleService.versionId(for: lang)).inserted
        }
    }
}

// MARK: - Helpers

private enum ProbeStats {
    static func median(_ samples: [Int]) -> Int? {
        guard !samples.isEmpty else { return nil }
        let sorted = samples.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid] + 1) / 2
    }

    /// Nearest-rank 90th percentile.
    static func p90(_ samples: [Int]) -> Int? {
        guard !samples.isEmpty else { return nil }
        let sorted = samples.sorted()
        let rank = Int((0.9 * Double(sorted.count)).rounded(.up))
        return sorted[min(max(rank, 1), sorted.count) - 1]
    }
}

private enum ProbeCoding {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

@MainActor
private enum ProbeDevice {
    /// e.g. "iPhone (iPhone15,4)". On the simulator, the simulated model's identifier.
    static let model: String = {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        let identifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"].map { "\($0), simulator" } ?? machine
        return "\(UIDevice.current.model) (\(identifier))"
    }()

    static let osVersion: String = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
}

private func elapsedMs(since start: ContinuousClock.Instant) -> Int {
    let parts = (ContinuousClock.now - start).components
    return Int(parts.seconds) * 1000 + Int(parts.attoseconds / 1_000_000_000_000_000)
}

/// Operator copy for this DEBUG-only screen (English by design; see the header comment).
private enum ProbeCopy {
    static let title = "Probes"
    static let setupHeading = "Conditions"
    static let networkLabel = "Network"
    static let networkPrompt = "e.g. venue Wi-Fi"
    static let networkRequired = "Type the network before running. Every number must state N, device, network and date."
    static let coldToggle = "P3 cold start"
    static let coldToggleHint = "Clears the SDK's CSBS chapter cache before P3 (memory, disk and any downloaded copy of CSBS)."
    static let deviceLine = "Device: %@ · %@"
    static let backendLine = "Group backend: %@"
    static let backendLive = "live (Supabase)"
    static let backendLocal = "local demo (translate returns [:])"
    static let honestyLine = "Results go to Documents/probes-<date>.json. No keys, URLs or text are stored."
    static let runAll = "Run all"
    static let runAllHint = "Runs P1 to the cancel drill in order. Each result is saved as soon as it finishes."
    static let run = "Run"
    static let runAccessibility = "Run %@"
    static let cancel = "Cancel"
    static let cancelled = "Cancelled. Nothing was saved for this probe."
    static let queued = "Queued"
    static let notRun = "Not run yet"
    static let preparing = "Preparing…"
    static let progress = "%d of %d"
    static let fetchingSource = "Fetching source text…"
    static let clearingCache = "Clearing chapter cache…"
    static let details = "Details"
    static let conditions = "%@ · %@ · %@ · %@"
    static let statN = "N"
    static let statMedian = "Median"
    static let statP90 = "p90"
    static let statMax = "Max"
    static let statFailures = "Failures"
    static let statTimeouts = "Timeouts"
    static let msValue = "%d ms"
    static let noValue = "—"
    static let exportHeading = "Results file"
    static let savedLine = "%d results saved to %@"
    static let nothingSaved = "No results saved yet."
    static let export = "Export results"
    static let retrySave = "Try saving again"
    static let saveFailed = "%d result(s) not saved yet: %@"
    static let drillFallbackText = "We read the same passage together and talked about it afterwards."
    static let selfCheckHeading = "Self-checks"
    static let selfCheckHint = "Checks the rules the demo leans on (language tile, plan names, copyright line, translation clean-up, server queue) in code on this phone. No network; nothing is saved. Not a substitute for unit tests."
    static let selfCheckRun = "Run self-checks"
    static let selfCheckTotal = "%d of %d passed"
    static let selfCheckSuite = "%@: %d/%d"
}
#endif
