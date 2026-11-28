import SwiftUI
import UIKit

// OWNER: Kynaston.
// Light / Dark / Match phone, chosen in Settings. Stored in UserDefaults and applied to every
// window (so sheets and full-screen covers follow too). Light is the default.

enum AppAppearance: String, CaseIterable, Identifiable {
    case light, dark, system

    static let storageKey = "valley.appearance"
    /// Light is the deliberate default. ValleyApp and SettingsView both read it, so the style the
    /// app applies and the option Settings shows as selected cannot drift apart.
    static let defaultValue: AppAppearance = .light

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .light: "sun.max"
        case .dark: "moon"
        case .system: "iphone"
        }
    }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: .unspecified
        }
    }

    func title(_ lang: AppLang) -> String {
        let table: [AppLang: String] = switch self {
        case .light: [.en: "Light", .zhHans: "浅色", .ms: "Cerah", .ta: "வெளிர்"]
        case .dark: [.en: "Dark", .zhHans: "深色", .ms: "Gelap", .ta: "இருண்ட"]
        case .system: [.en: "Match phone", .zhHans: "跟随手机", .ms: "Ikut telefon", .ta: "தொலைபேசியைப் பின்பற்று"]
        }
        return table[lang] ?? table[.en] ?? rawValue
    }

    static func sectionTitle(_ lang: AppLang) -> String {
        [.en: "Appearance", .zhHans: "外观", .ms: "Penampilan", .ta: "தோற்றம்"][lang] ?? "Appearance"
    }

    /// Applies the style to every window of the app. (`.preferredColorScheme(nil)` doesn't reliably
    /// switch back to the phone's setting, so the window override is used instead.)
    @MainActor
    func apply() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = interfaceStyle
            }
        }
    }
}
