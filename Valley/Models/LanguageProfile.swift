import Foundation
import Observation

// OWNER: Evan (Lane C).
// This is a minimal implementation of the shared contract so Kynaston's and
// Jiawei's lanes compile and run. Evan: replace freely with E2, but keep the
// public shape (AppLang, LanguageProfile, LanguageProfileStore.profile /
// .currentMemberId) unchanged — other lanes depend on it.

enum AppLang: String, CaseIterable, Codable, Identifiable, Sendable {
    case en = "en"
    case zhHans = "zh-Hans"
    case ms = "ms"
    case ta = "ta"
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .en: "English"
        case .zhHans: "简体中文"
        case .ms: "Bahasa Melayu"
        case .ta: "தமிழ்"
        }
    }
}

struct LanguageProfile: Codable, Equatable, Sendable {
    var primary: AppLang
    var heart: AppLang? // nil = one-language reader (show ZERO multilingual UI)
    var isMultilingual: Bool { heart != nil && heart != primary }
}

@MainActor
@Observable final class LanguageProfileStore {
    var profile: LanguageProfile {
        didSet { save() }
    }
    var currentMemberId: UUID { // maps to demo persona in Supabase
        didSet { save() }
    }

    private static let profileKey = "bridgeword.languageProfile"
    private static let memberKey = "bridgeword.currentMemberId"

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.profileKey),
           let saved = try? JSONDecoder().decode(LanguageProfile.self, from: data) {
            profile = saved
        } else {
            profile = DemoPersona.sarah.profile
        }
        if let raw = defaults.string(forKey: Self.memberKey), let id = UUID(uuidString: raw) {
            currentMemberId = id
        } else {
            currentMemberId = DemoPersona.sarah.memberId
        }
    }

    func apply(_ persona: DemoPersona) {
        profile = persona.profile
        currentMemberId = persona.memberId
    }

    private func save() {
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: Self.profileKey)
        }
        defaults.set(currentMemberId.uuidString, forKey: Self.memberKey)
    }
}

/// The three seeded Supabase personas (fixed UUIDs match supabase/migrations seed SQL).
enum DemoPersona: String, CaseIterable, Identifiable, Sendable {
    case sarah, wei, ahMa
    var id: String { rawValue }

    var memberId: UUID {
        switch self {
        case .sarah: SeedIDs.sarah
        case .wei: SeedIDs.wei
        case .ahMa: SeedIDs.ahMa
        }
    }

    var label: String {
        switch self {
        case .sarah: "Sarah (EN only)"
        case .wei: "Wei (EN + 中文)"
        case .ahMa: "Ah Ma (中文 only)"
        }
    }

    var profile: LanguageProfile {
        switch self {
        case .sarah: LanguageProfile(primary: .en, heart: nil)
        case .wei: LanguageProfile(primary: .en, heart: .zhHans)
        case .ahMa: LanguageProfile(primary: .zhHans, heart: nil)
        }
    }
}
