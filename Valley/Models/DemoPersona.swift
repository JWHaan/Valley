import Foundation

/// The three seeded demo members of "Tan Family Cell Group".
///
/// Kynaston: these UUIDs are the source of truth. Use exactly these in the Supabase seed SQL
/// (`members.id`, `groups.id`) so the persona switcher lines up with the database.
enum DemoPersona: String, CaseIterable, Identifiable, Sendable {
    case sarah
    case wei
    case ahMa

    static let groupId = UUID(uuidString: "00000000-0000-0000-0000-0000000000a1")!

    var id: String { rawValue }

    var memberId: UUID {
        switch self {
        case .sarah: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        case .wei: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        case .ahMa: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
        }
    }

    var name: String {
        switch self {
        case .sarah: "Sarah"
        case .wei: "Wei"
        case .ahMa: "Ah Ma"
        }
    }

    var profile: LanguageProfile {
        switch self {
        case .sarah: LanguageProfile(primary: .en, heart: nil)
        case .wei: LanguageProfile(primary: .en, heart: .zhHans)
        case .ahMa: LanguageProfile(primary: .zhHans, heart: nil)
        }
    }

    /// e.g. "EN only", "EN + 中文"
    var languageSummary: String {
        switch self {
        case .sarah: "EN only"
        case .wei: "EN + 中文"
        case .ahMa: "中文 only"
        }
    }

    var initials: String { String(name.prefix(1)) }

    /// After real onboarding we still need a member row for Supabase; pick the persona
    /// whose languages are closest to what the user chose.
    static func closestMatch(for profile: LanguageProfile) -> DemoPersona {
        if let exact = allCases.first(where: { $0.profile == profile }) { return exact }
        if profile.isMultilingual { return .wei }
        return profile.primary == .en ? .sarah : .ahMa
    }
}
