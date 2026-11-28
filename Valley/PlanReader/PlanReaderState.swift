import Foundation
import Observation

// MARK: - Daily reader state

/// Step navigation + per-step completion for one day of one plan. Completion is saved
/// locally; finishing the whole day is reported back so the group check-in can fire.
@MainActor
@Observable final class DailyReaderModel {
    let plan: ReadingPlan
    let day: ReadingPlanDay
    let steps: [PlanStep]

    var stepIndex: Int
    private(set) var completed: Set<PlanStep>

    private let defaults: UserDefaults
    private var storageKey: String { "planReader.\(plan.id).day\(day.day).steps" }

    init(plan: ReadingPlan, day: ReadingPlanDay, defaults: UserDefaults = .standard) {
        self.plan = plan
        self.day = day
        self.steps = day.steps
        self.defaults = defaults
        var saved: Set<PlanStep> = []
        if let data = defaults.data(forKey: "planReader.\(plan.id).day\(day.day).steps"),
           let decoded = try? JSONDecoder().decode(Set<PlanStep>.self, from: data) {
            saved = decoded
        }
        completed = saved
        // Resume at the first unfinished step.
        stepIndex = day.steps.firstIndex { !saved.contains($0) } ?? 0
    }

    var step: PlanStep { steps[stepIndex] }
    var isFirst: Bool { stepIndex == 0 }
    var isLast: Bool { stepIndex == steps.count - 1 }
    var isDayComplete: Bool { steps.allSatisfy(completed.contains) }

    func isComplete(_ step: PlanStep) -> Bool { completed.contains(step) }

    func goNext() { if !isLast { stepIndex += 1 } }
    func goPrevious() { if !isFirst { stepIndex -= 1 } }

    /// Marks the current step done and advances. Returns true if this finished the day.
    @discardableResult
    func completeCurrentStep() -> Bool {
        let wasComplete = isDayComplete
        completed.insert(step)
        persist()
        if !isLast { stepIndex += 1 }
        return !wasComplete && isDayComplete
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(completed) {
            defaults.set(data, forKey: storageKey)
        }
    }
}

// MARK: - Bilingual settings

/// How the secondary language is shown in the plan reader. Remembered per member, so a
/// persona switch never inherits another reader's mode. Until `use(memberId:)` runs the
/// settings are `.off` and nothing is written.
@MainActor
@Observable final class BilingualSettings {
    enum Mode: String, CaseIterable, Identifiable {
        case off
        /// Each paragraph followed by its translation, smaller and tinted.
        case inline
        /// Paragraphs (or Bible cards) side by side / stacked in pairs.
        case parallel
        var id: String { rawValue }
    }

    var mode: Mode {
        didSet {
            guard let suffix = keySuffix, !isReloading else { return }
            defaults.set(mode.rawValue, forKey: Key.mode(suffix))
        }
    }

    /// nil = use the reader's heart language (or the first other language).
    var secondaryOverride: AppLang? {
        didSet {
            guard let suffix = keySuffix, !isReloading else { return }
            if let secondaryOverride {
                defaults.set(secondaryOverride.rawValue, forKey: Key.secondary(suffix))
            } else {
                defaults.removeObject(forKey: Key.secondary(suffix))
            }
        }
    }

    private let defaults: UserDefaults
    /// The member these settings belong to (uuidString). nil until `use(memberId:)`.
    private var keySuffix: String?
    /// True while `use(memberId:)` loads values, so the observers do not write them back.
    private var isReloading = false

    private enum Key {
        static func mode(_ suffix: String) -> String { "planReader.bilingual.mode.\(suffix)" }
        static func secondary(_ suffix: String) -> String { "planReader.bilingual.secondary.\(suffix)" }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mode = .off
        secondaryOverride = nil
    }

    /// Switches to `memberId`'s saved settings. A member with nothing saved starts at `.off`.
    /// The old shared (unkeyed) values are deliberately not migrated.
    func use(memberId: UUID) {
        let suffix = memberId.uuidString
        isReloading = true
        defer { isReloading = false }
        keySuffix = suffix
        mode = Mode(rawValue: defaults.string(forKey: Key.mode(suffix)) ?? "") ?? .off
        secondaryOverride = defaults.string(forKey: Key.secondary(suffix)).flatMap(AppLang.init(rawValue:))
    }

    func secondary(for profile: LanguageProfile) -> AppLang {
        if let secondaryOverride, secondaryOverride != profile.primary { return secondaryOverride }
        if let heart = profile.effectiveHeart { return heart }
        return profile.primary == .en ? .zhHans : .en
    }

    /// The secondary language when bilingual display is on, else nil.
    /// Always nil for a one-language reader, whatever is saved.
    func active(for profile: LanguageProfile) -> AppLang? {
        guard profile.isMultilingual, mode != .off else { return nil }
        return secondary(for: profile)
    }
}

// MARK: - Reader UI strings (profile language, like PlanStrings)
// ms/ta: UNREVIEWED machine-drafted, needs a native reader

enum ReaderStrings {
    enum Key {
        case startPlan, readToday, continueDay, dayOf, daysCount, completedDays, about, days
        case devotional, scripture, talkItOver, previous, next, completeStep, finishDay
        case dayComplete, dayCompleteBody, backToPlan, reflect, discuss, pray, openGroupTalk
        case bilingual, off, inline, parallel, showIn, readFullChapter, viewOriginal, planComplete
        case verseNumber
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let table = table(key)
        let format = table[lang] ?? table[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .startPlan: [.en: "Start Plan", .zhHans: "开始计划", .ms: "Mulakan Rancangan", .ta: "திட்டத்தைத் தொடங்கு"]
        case .readToday: [.en: "Read Today", .zhHans: "阅读今天", .ms: "Baca Hari Ini", .ta: "இன்று வாசி"]
        case .continueDay: [.en: "Continue Day %d", .zhHans: "继续第 %d 天", .ms: "Teruskan Hari %d", .ta: "நாள் %d-ஐத் தொடரு"]
        case .dayOf: [.en: "Day %d of %d", .zhHans: "第 %d 天 · 共 %d 天", .ms: "Hari %d daripada %d", .ta: "நாள் %d / %d"]
        case .daysCount: [.en: "%d Days", .zhHans: "%d 天", .ms: "%d Hari", .ta: "%d நாட்கள்"]
        case .completedDays: [.en: "%d of %d days complete", .zhHans: "已完成 %d / %d 天", .ms: "%d daripada %d hari selesai", .ta: "%d / %d நாட்கள் முடிந்தது"]
        case .about: [.en: "About this plan", .zhHans: "关于此计划", .ms: "Tentang rancangan ini", .ta: "இந்தத் திட்டத்தைப் பற்றி"]
        case .days: [.en: "Days", .zhHans: "每日内容", .ms: "Hari", .ta: "நாட்கள்"]
        case .devotional: [.en: "Devotional", .zhHans: "默想", .ms: "Renungan", .ta: "தியானம்"]
        case .scripture: [.en: "Scripture", .zhHans: "经文", .ms: "Firman", .ta: "வேதவசனம்"]
        case .talkItOver: [.en: "Talk It Over", .zhHans: "一起谈谈", .ms: "Bincangkan", .ta: "பேசிப்பாருங்கள்"]
        case .previous: [.en: "Previous", .zhHans: "上一步", .ms: "Sebelum", .ta: "முந்தைய"]
        case .next: [.en: "Next", .zhHans: "下一步", .ms: "Seterusnya", .ta: "அடுத்து"]
        case .completeStep: [.en: "Complete", .zhHans: "完成", .ms: "Selesai", .ta: "முடிந்தது"]
        case .finishDay: [.en: "Finish Day", .zhHans: "完成今天", .ms: "Selesaikan Hari", .ta: "நாளை முடி"]
        case .dayComplete: [.en: "Day %d complete", .zhHans: "第 %d 天已完成", .ms: "Hari %d selesai", .ta: "நாள் %d முடிந்தது"]
        case .dayCompleteBody: [.en: "Your group can see you've checked in.", .zhHans: "你的小组会看到你已打卡。", .ms: "Kumpulanmu dapat melihat kamu sudah selesai.", .ta: "நீங்கள் முடித்ததை உங்கள் குழு காணும்."]
        case .backToPlan: [.en: "Back to Plan", .zhHans: "返回计划", .ms: "Kembali ke Rancangan", .ta: "திட்டத்திற்குத் திரும்பு"]
        case .reflect: [.en: "Reflect", .zhHans: "反思", .ms: "Renung", .ta: "சிந்தியுங்கள்"]
        case .discuss: [.en: "Discuss", .zhHans: "讨论", .ms: "Bincang", .ta: "கலந்துரையாடுங்கள்"]
        case .pray: [.en: "Pray", .zhHans: "祷告", .ms: "Berdoa", .ta: "ஜெபியுங்கள்"]
        case .openGroupTalk: [.en: "Share in Group Talk", .zhHans: "在小组分享中分享", .ms: "Kongsi dalam Perbincangan Kumpulan", .ta: "குழு உரையாடலில் பகிருங்கள்"]
        case .bilingual: [.en: "Bilingual", .zhHans: "双语", .ms: "Dwibahasa", .ta: "இருமொழி"]
        case .off: [.en: "Off", .zhHans: "关闭", .ms: "Tutup", .ta: "நிறுத்து"]
        case .inline: [.en: "Inline translation", .zhHans: "逐段对照", .ms: "Terjemahan sebaris", .ta: "பத்தி வாரியாக"]
        case .parallel: [.en: "Side by side", .zhHans: "并排对照", .ms: "Sebelah-menyebelah", .ta: "பக்கம் பக்கமாக"]
        case .showIn: [.en: "Second language", .zhHans: "第二语言", .ms: "Bahasa kedua", .ta: "இரண்டாம் மொழி"]
        case .readFullChapter: [.en: "Read full chapter", .zhHans: "阅读整章", .ms: "Baca seluruh pasal", .ta: "முழு அதிகாரத்தையும் வாசி"]
        case .viewOriginal: [.en: "View original plan on YouVersion", .zhHans: "在 YouVersion 查看原计划", .ms: "Lihat rancangan asal di YouVersion", .ta: "YouVersion-இல் மூலத் திட்டத்தைக் காண்க"]
        case .planComplete: [.en: "Plan complete", .zhHans: "计划已完成", .ms: "Rancangan selesai", .ta: "திட்டம் முடிந்தது"]
        case .verseNumber: [.en: "Verse %d", .zhHans: "第 %d 节", .ms: "Ayat %d", .ta: "வசனம் %d"]
        }
    }
}
