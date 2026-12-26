import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    static let storageKey = "PreferredLanguage"

    var id: String { rawValue }

    func locale(for systemLocale: Locale) -> Locale {
        self == .system ? systemLocale : Locale(identifier: rawValue)
    }
}
