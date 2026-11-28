import Foundation
import Observation

// MARK: - Shared contract (Evan owns). Tell Evan before changing anything in this file.

enum AppLang: String, CaseIterable, Codable, Identifiable, Sendable {
    case en = "en"
    case zhHans = "zh-Hans"
    case ms = "ms"
    case ta = "ta"

    var id: String { rawValue }

    /// Name of the language written in that language (used in pickers).
    var displayName: String {
        switch self {
        case .en: "English"
        case .zhHans: "简体中文"
        case .ms: "Bahasa Melayu"
        case .ta: "தமிழ்"
        }
    }

    /// English name, handy as a secondary caption under `displayName`.
    var englishName: String {
        switch self {
        case .en: "English"
        case .zhHans: "Chinese (Simplified)"
        case .ms: "Malay"
        case .ta: "Tamil"
        }
    }

    var locale: Locale { Locale(identifier: rawValue) }
}

struct LanguageProfile: Codable, Equatable, Sendable {
    var primary: AppLang
    /// nil = one-language reader. Show ZERO multilingual UI.
    var heart: AppLang?

    var isMultilingual: Bool { heart != nil && heart != primary }

    /// The heart language only when it differs from primary. Use this to gate Peek etc.
    var effectiveHeart: AppLang? { isMultilingual ? heart : nil }

    static let `default` = LanguageProfile(primary: .en, heart: nil)
}

// MARK: - Store

/// App-wide language profile, injected at the root with `.environment(store)`.
/// Read it in any view with `@Environment(LanguageProfileStore.self) private var languageStore`.
@MainActor
@Observable
final class LanguageProfileStore {
    var profile: LanguageProfile {
        didSet { persist() }
    }

    /// Maps to a member row in Supabase (see `DemoPersona`).
    var currentMemberId: UUID {
        didSet { persist() }
    }

    var hasCompletedOnboarding: Bool {
        didSet { persist() }
    }

    var isMultilingual: Bool { profile.isMultilingual }

    private let defaults: UserDefaults

    private enum Key {
        static let profile = "languageProfile.v1"
        static let memberId = "currentMemberId.v1"
        static let onboarded = "hasCompletedOnboarding.v1"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: Key.profile),
           let saved = try? JSONDecoder().decode(LanguageProfile.self, from: data) {
            profile = saved
        } else {
            profile = .default
        }

        if let raw = defaults.string(forKey: Key.memberId), let id = UUID(uuidString: raw) {
            currentMemberId = id
        } else {
            currentMemberId = DemoPersona.sarah.memberId
        }

        hasCompletedOnboarding = defaults.bool(forKey: Key.onboarded)
    }

    /// Finish onboarding with the chosen languages.
    func completeOnboarding(primary: AppLang, heart: AppLang?) {
        profile = LanguageProfile(primary: primary, heart: heart == primary ? nil : heart)
        currentMemberId = DemoPersona.closestMatch(for: profile).memberId
        hasCompletedOnboarding = true
    }

    /// Change the reading language. Clears the heart language if it would now match.
    func setPrimary(_ lang: AppLang) {
        var next = profile
        next.primary = lang
        if next.heart == lang { next.heart = nil }
        profile = next
    }

    func setHeart(_ lang: AppLang?) {
        profile.heart = (lang == profile.primary) ? nil : lang
    }

    /// Hidden demo switcher: become one of the seeded Supabase personas.
    func switchTo(_ persona: DemoPersona) {
        profile = persona.profile
        currentMemberId = persona.memberId
        hasCompletedOnboarding = true
    }

    var currentPersona: DemoPersona? {
        DemoPersona.allCases.first { $0.memberId == currentMemberId }
    }

    func resetOnboarding() {
        hasCompletedOnboarding = false
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: Key.profile)
        }
        defaults.set(currentMemberId.uuidString, forKey: Key.memberId)
        defaults.set(hasCompletedOnboarding, forKey: Key.onboarded)
    }
}
