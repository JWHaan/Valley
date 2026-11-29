import SwiftUI
import YouVersionPlatform

// OWNER: Kynaston.
//
// Plans in every language, at the top of Plans → Find plans.
//
// The problem: in YouVersion a reader only ever sees plans published in their own language.
// Here anyone can browse plans written in 中文, Bahasa Melayu, தமிழ், Español… and read them in
// their own language. Tapping a plan written in another language opens a preview with an
// "English | 简体中文" switch, so the translation can be compared with the original, then
// "Read in English" opens the whole plan translated (TranslatedPlanView).
//
// Hosted inside PlansTabView's scroll view and NavigationStack. Opening a plan sets
// `openPlanId`; PlansTabView pushes TranslatedPlanView for it (a navigationDestination can't
// live inside its lazy stack).

struct DiscoverPlansView: View {
    @Binding var openPlanId: String?

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(ContentTranslator.self) private var translator

    enum Filter: Hashable {
        case mine, all
        case language(LanguageTag)
    }

    @State private var filter: Filter = .mine
    @State private var preview: LibraryPlan?
    /// Plan to open once the preview sheet has finished closing.
    @State private var openAfterPreview: String?

    private var lang: AppLang { languages.profile.primary }

    /// The group plans are listed by PlansTabView right below, so they're left out here.
    private var library: [LibraryPlan] { PlanLibrary.all.filter { !$0.isFeatured } }

    private var myTags: [LanguageTag] {
        [lang.rawValue] + (languages.profile.effectiveHeart.map { [$0.rawValue] } ?? [])
    }

    private func isMine(_ entry: LibraryPlan) -> Bool {
        entry.languages.contains { tag in myTags.contains { Self.sameLanguage($0, tag) } }
    }

    /// Every language some plan is written in: mine first, then the app's, then the rest.
    private var allTags: [LanguageTag] {
        let present = Set(library.flatMap(\.languages))
        let ordered = myTags + AppLang.allCases.map(\.rawValue) + present.sorted()
        var seen = Set<String>()
        return ordered.filter { tag in
            present.contains(where: { Self.sameLanguage($0, tag) }) && seen.insert(Self.base(tag)).inserted
        }
    }

    private func plans(in tag: LanguageTag) -> [LibraryPlan] {
        library.filter { $0.languages.contains { Self.sameLanguage($0, tag) } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            filterBar
                .padding(.bottom, 16)
            content
                .padding(.bottom, 28)
        }
        .sheet(item: $preview, onDismiss: {
            if let id = openAfterPreview {
                openAfterPreview = nil
                openPlanId = id
            }
        }) { entry in
            PlanLanguagePreview(entry: entry) {
                openAfterPreview = entry.id
                preview = nil
            }
        }
        .task(id: "\(filter)|\(lang.rawValue)") {
            await translateTitles()
        }
    }

    // MARK: Filter chips

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(PlanDiscoverStrings.t(.myLanguages, lang), icon: "person.fill", .mine)
                chip(PlanDiscoverStrings.t(.allLanguages, lang), icon: "globe", .all)
                ForEach(allTags, id: \.self) { tag in
                    chip(Self.nativeName(tag), icon: nil, .language(tag))
                }
            }
            .padding(.horizontal, ValleyTheme.margin)
        }
    }

    private func chip(_ title: String, icon: String?, _ value: Filter) -> some View {
        let isOn = filter == value
        return Button {
            withAnimation(.snappy) { filter = value }
        } label: {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.caption.weight(.bold)) }
                Text(title).font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(isOn ? Color(.systemBackground) : Color.primary)
            .background(isOn ? Color.primary : Color(.secondarySystemFill), in: .capsule)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        switch filter {
        case .mine:
            let mine = library.filter(isMine)
            let others = library.filter { !isMine($0) }
            VStack(alignment: .leading, spacing: 24) {
                if !others.isEmpty {
                    worldBanner
                }
                if !mine.isEmpty {
                    row(PlanDiscoverStrings.t(.inYourLanguages, lang), subtitle: nil, mine)
                }
                if !others.isEmpty {
                    row(PlanDiscoverStrings.t(.fromOtherLanguages, lang),
                        subtitle: PlanDiscoverStrings.t(.translatedForYou, lang, lang.displayName), others)
                }
            }

        case .all:
            VStack(alignment: .leading, spacing: 24) {
                ForEach(allTags, id: \.self) { tag in
                    let list = plans(in: tag)
                    if !list.isEmpty {
                        row(Self.nativeName(tag), subtitle: nil, list) {
                            withAnimation(.snappy) { filter = .language(tag) }
                        }
                    }
                }
            }

        case .language(let tag):
            let list = plans(in: tag)
            if list.isEmpty {
                ContentUnavailableView(PlanDiscoverStrings.t(.noPlans, lang), systemImage: "books.vertical")
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if !myTags.contains(where: { Self.sameLanguage($0, tag) }) {
                        Label(PlanDiscoverStrings.t(.translatedForYou, lang, lang.displayName), systemImage: "translate")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, ValleyTheme.margin)
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14, alignment: .top),
                                        GridItem(.flexible(), spacing: 14, alignment: .top)],
                              alignment: .leading, spacing: 20) {
                        ForEach(list) { entry in
                            PlanCard(entry: entry, width: nil) { open(entry) }
                        }
                    }
                    .padding(.horizontal, ValleyTheme.margin)
                }
            }
        }
    }

    /// The demo's way in: "Plans from every language, read them in English".
    private var worldBanner: some View {
        Button {
            withAnimation(.snappy) { filter = .all }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "globe.asia.australia.fill")
                    .font(.system(size: 34))
                VStack(alignment: .leading, spacing: 3) {
                    Text(PlanDiscoverStrings.t(.worldTitle, lang))
                        .font(.headline)
                    Text(PlanDiscoverStrings.t(.worldSubtitle, lang, lang.displayName))
                        .font(.subheadline)
                        .opacity(0.9)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .opacity(0.8)
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(
                LinearGradient(colors: [Color(hex: "3F51B5"), Color(hex: "00897B")],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: 18)
            )
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, ValleyTheme.margin)
    }

    private func row(_ title: String, subtitle: String?, _ list: [LibraryPlan],
                     seeAll: (() -> Void)? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title3.weight(.bold))
                    if let subtitle {
                        Text(subtitle).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let seeAll {
                    Button(PlanDiscoverStrings.t(.seeAll, lang), action: seeAll)
                        .font(.subheadline.weight(.semibold))
                }
            }
            .padding(.horizontal, ValleyTheme.margin)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(list) { entry in
                        PlanCard(entry: entry, width: 210) { open(entry) }
                    }
                }
                .padding(.horizontal, ValleyTheme.margin)
            }
        }
    }

    // MARK: Actions

    /// Plans in your language open straight away; others open the translate preview first.
    private func open(_ entry: LibraryPlan) {
        if entry.plan.title.authored(lang) != nil {
            openPlanId = entry.id
        } else {
            preview = entry
        }
    }

    /// Titles of plans in other languages are translated (and remembered) so they can be read.
    private func translateTitles() async {
        var bySource: [LanguageTag: [String]] = [:]
        for entry in library where entry.plan.title.authored(lang) == nil {
            if let source = entry.plan.title.translationSource {
                bySource[source.tag, default: []].append(source.text)
            }
        }
        for (tag, titles) in bySource {
            _ = await translator.translate(titles, from: Locale.Language(identifier: tag), to: lang)
        }
    }

    // MARK: Language helpers

    nonisolated static func base(_ tag: LanguageTag) -> String {
        tag.split(separator: "-").first.map(String.init) ?? tag
    }

    nonisolated static func sameLanguage(_ a: LanguageTag, _ b: LanguageTag) -> Bool {
        a == b || base(a) == base(b)
    }

    /// A language's name written in that language: "简体中文", "Bahasa Melayu", "Español".
    nonisolated static func nativeName(_ tag: LanguageTag) -> String {
        if let app = AppLang(rawValue: tag) { return app.displayName }
        let locale = Locale(identifier: tag)
        return locale.localizedString(forIdentifier: tag)?.capitalized(with: locale) ?? tag
    }

    /// Compact badge: "EN", "中文", "BM", "தமிழ்", "ES".
    nonisolated static func shortName(_ tag: LanguageTag) -> String {
        switch base(tag) {
        case "zh": "中文"
        case "ms": "BM"
        case "ta": "தமிழ்"
        default: base(tag).uppercased()
        }
    }
}

// MARK: - Plan card

private struct PlanCard: View {
    let entry: LibraryPlan
    let width: CGFloat?
    let onOpen: () -> Void

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(ContentTranslator.self) private var translator

    var body: some View {
        let lang = languages.profile.primary
        let isForeign = entry.plan.title.authored(lang) == nil
        let source = entry.languages.first ?? lang.rawValue
        let original = entry.plan.title.translationSource?.text ?? ""
        let shown = translator.text(entry.plan.title, in: lang)
        let worksForGroup = !group.members.isEmpty && group.members.allSatisfy { member in
            entry.languages.contains { DiscoverPlansView.sameLanguage($0, member.primaryLang.rawValue) }
        }

        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 7) {
                PlanCover(entry: entry, title: isForeign ? original : shown, large: false)
                    .aspectRatio(16 / 10, contentMode: .fit)
                    .overlay(alignment: .topLeading) {
                        Text(ReaderStrings.t(.daysCount, lang, entry.plan.totalDays))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.3), in: .capsule)
                            .padding(8)
                    }
                    .clipShape(.rect(cornerRadius: 14))

                Text(shown)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if isForeign {
                    // "简体中文 → English": the whole point, in one glance.
                    Label("\(DiscoverPlansView.nativeName(source)) → \(lang.displayName)", systemImage: "translate")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .lineLimit(1)
                } else {
                    Text(entry.languages.map(DiscoverPlansView.shortName).joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if worksForGroup {
                    Label(PlanDiscoverStrings.t(.worksForGroup, lang), systemImage: "person.2.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color(hex: "2E7D32"))
                }
            }
            .frame(width: width, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
    }
}

/// YouVersion-style cover art: a colour image with the plan's title printed on it.
private struct PlanCover: View {
    let entry: LibraryPlan
    let title: String
    let large: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: entry.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: entry.symbol)
                .font(.system(size: large ? 110 : 70, weight: .thin))
                .foregroundStyle(.white.opacity(0.22))
                .rotationEffect(.degrees(-8))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(large ? 16 : 10)
            LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
            Text(title)
                .font(large ? .title2.weight(.heavy) : .headline.weight(.heavy))
                .foregroundStyle(.white)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                .padding(large ? 18 : 12)
        }
    }
}

// MARK: - Preview: translated ↔ original

/// Sheet for a plan written in another language: flip between the reader's language and the
/// original, then read the whole plan translated.
private struct PlanLanguagePreview: View {
    let entry: LibraryPlan
    let onRead: () -> Void

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(ContentTranslator.self) private var translator
    @Environment(\.dismiss) private var dismiss

    @State private var showOriginal = false

    private var lang: AppLang { languages.profile.primary }
    private var plan: ReadingPlan { entry.plan }
    private var sourceTag: LanguageTag { plan.languages.first ?? plan.title.translationSource?.tag ?? "en" }
    private var sourceName: String { DiscoverPlansView.nativeName(sourceTag) }

    /// The plan with whatever translations are ready.
    private var translated: ReadingPlan { translator.localized(plan, to: lang) }
    private var progress: ContentTranslator.PlanProgress? { translator.progress(of: plan, to: lang) }
    private var isReady: Bool { translated.title.authored(lang) != nil }
    private var failed: Bool {
        guard let progress else { return false }
        return progress.isFinished && progress.done == 0 && progress.failed > 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PlanCover(entry: entry, title: original(plan.title), large: true)
                        .frame(height: 180)
                        .clipShape(.rect(cornerRadius: 18))

                    Label(PlanDiscoverStrings.t(.originallyIn, lang, sourceName), systemImage: "globe")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Picker("", selection: $showOriginal.animation(.easeInOut(duration: 0.3))) {
                        Text(lang.displayName).tag(false)
                        Text(sourceName).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: showOriginal)

                    excerpt
                        .animation(.easeInOut(duration: 0.3), value: isReady)

                    Text(PlanDiscoverStrings.t(.usuallyOnlyFor, lang, sourceName))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: onRead) {
                    Label(PlanDiscoverStrings.t(.readIn, lang, lang.displayName), systemImage: "book")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(.bar)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark.circle.fill") }
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(PlanDiscoverStrings.t(.close, lang))
                }
            }
        }
        .presentationDragIndicator(.visible)
        .task(id: lang) {
            // Title, description and Day 1 first, so the preview fills in quickly.
            await translator.prepare(plan, to: lang, startingWith: 1)
        }
    }

    /// Title, description and the start of Day 1, in the chosen side of the switch.
    @ViewBuilder private var excerpt: some View {
        let day = plan.days.first
        let tDay = translated.days.first
        VStack(alignment: .leading, spacing: 12) {
            if !showOriginal && !isReady {
                status
            }
            Text(pick(plan.title, translated.title))
                .font(.title2.weight(.bold))
                .contentTransition(.opacity)
            Text(pick(plan.about, translated.about))
                .font(.body)
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)

            if let day, let tDay {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(PlanDiscoverStrings.t(.dayOne, lang).uppercased())
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.accentColor)
                        if let ref = day.scripture.first {
                            Text("· " + ref.passageRef.label(in: showOriginal ? (AppLang(rawValue: sourceTag) ?? lang) : lang))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(pick(day.title, tDay.title))
                        .font(.headline)
                        .contentTransition(.opacity)
                    if let first = day.devotional.first, let tFirst = tDay.devotional.first {
                        Text(pick(first.text, tFirst.text))
                            .font(.body)
                            .lineSpacing(3)
                            .contentTransition(.opacity)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
            }
        }
        .opacity(!showOriginal && !isReady && !failed ? 0.45 : 1)
    }

    @ViewBuilder private var status: some View {
        if failed {
            HStack(spacing: 8) {
                Label(PlanStrings.t(.translateFailed, lang), systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button(PlanStrings.t(.retry, lang)) {
                    Task { await translator.retry(plan, to: lang) }
                }
                .font(.footnote.weight(.semibold))
            }
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(PlanDiscoverStrings.t(.translating, lang, lang.displayName))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Original text, or its translation once ready (until then the original, dimmed).
    private func pick(_ originalText: LocalizedText, _ translatedText: LocalizedText) -> String {
        if showOriginal { return original(originalText) }
        return translatedText.authored(lang) ?? original(originalText)
    }

    private func original(_ text: LocalizedText) -> String {
        text.values[sourceTag] ?? text.translationSource?.text ?? ""
    }
}

/// Slight shrink on press.
private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

// MARK: - Strings (follow the reader's profile language)

enum PlanDiscoverStrings {
    enum Key {
        case myLanguages, allLanguages, noPlans, worksForGroup, seeAll, close
        case worldTitle, worldSubtitle, inYourLanguages, fromOtherLanguages, translatedForYou
        case originallyIn, readIn, translating, usuallyOnlyFor, dayOne
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .myLanguages: [.en: "My languages", .zhHans: "我的语言", .ms: "Bahasa saya", .ta: "என் மொழிகள்"]
        case .allLanguages: [.en: "All languages", .zhHans: "所有语言", .ms: "Semua bahasa", .ta: "அனைத்து மொழிகள்"]
        case .noPlans: [.en: "No plans in this language yet", .zhHans: "暂无此语言的计划", .ms: "Belum ada rancangan dalam bahasa ini", .ta: "இந்த மொழியில் இன்னும் திட்டங்கள் இல்லை"]
        case .worksForGroup: [.en: "Works for your group", .zhHans: "适合你的小组", .ms: "Sesuai untuk kumpulan anda", .ta: "உங்கள் குழுவுக்கு ஏற்றது"]
        case .seeAll: [.en: "See all", .zhHans: "查看全部", .ms: "Lihat semua", .ta: "அனைத்தையும் பார்"]
        case .close: [.en: "Close", .zhHans: "关闭", .ms: "Tutup", .ta: "மூடு"]
        case .worldTitle: [.en: "Plans from every language", .zhHans: "来自各种语言的计划", .ms: "Rancangan dari setiap bahasa", .ta: "எல்லா மொழிகளிலிருந்தும் திட்டங்கள்"]
        case .worldSubtitle: [.en: "Written in 中文, Melayu, தமிழ் or Español. Read them in %@.", .zhHans: "原文为英文、马来文、泰米尔文或西班牙文，用%@阅读。", .ms: "Ditulis dalam English, 中文, தமிழ் atau Español. Baca dalam %@.", .ta: "English, 中文, Melayu அல்லது Español இல் எழுதப்பட்டவை. %@ இல் படியுங்கள்."]
        case .inYourLanguages: [.en: "In your languages", .zhHans: "你的语言", .ms: "Dalam bahasa anda", .ta: "உங்கள் மொழிகளில்"]
        case .fromOtherLanguages: [.en: "From other languages", .zhHans: "来自其他语言", .ms: "Dari bahasa lain", .ta: "பிற மொழிகளிலிருந்து"]
        case .translatedForYou: [.en: "Translated into %@ for you", .zhHans: "已为你翻译成%@", .ms: "Diterjemah ke %@ untuk anda", .ta: "உங்களுக்காக %@ இல் மொழிபெயர்க்கப்பட்டது"]
        case .originallyIn: [.en: "Originally written in %@", .zhHans: "原文为%@", .ms: "Asalnya ditulis dalam %@", .ta: "முதலில் %@ இல் எழுதப்பட்டது"]
        case .readIn: [.en: "Read in %@", .zhHans: "用%@阅读", .ms: "Baca dalam %@", .ta: "%@ இல் படி"]
        case .translating: [.en: "Translating into %@ on your iPhone…", .zhHans: "正在手机上翻译成%@…", .ms: "Menterjemah ke %@ pada iPhone anda…", .ta: "உங்கள் iPhone இல் %@ க்கு மொழிபெயர்க்கிறது…"]
        case .usuallyOnlyFor: [.en: "Normally only %@ readers would ever see this plan.", .zhHans: "通常只有%@读者才能看到这个计划。", .ms: "Biasanya hanya pembaca %@ dapat melihat rancangan ini.", .ta: "பொதுவாக %@ வாசகர்கள் மட்டுமே இந்தத் திட்டத்தைப் பார்ப்பார்கள்."]
        case .dayOne: [.en: "Day 1", .zhHans: "第 1 天", .ms: "Hari 1", .ta: "நாள் 1"]
        }
    }
}
