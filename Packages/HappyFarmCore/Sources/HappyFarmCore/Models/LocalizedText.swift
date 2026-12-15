import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable, Hashable {
    case vi
    case en

    public var displayName: String {
        switch self {
        case .vi: return "Tiếng Việt"
        case .en: return "English"
        }
    }

    public static func systemDefault(locale: Locale = .current) -> AppLanguage {
        let code = locale.language.languageCode?.identifier.lowercased() ?? "en"
        return code == "vi" ? .vi : .en
    }
}

public struct LocalizedText: Codable, Equatable, Hashable, Sendable {
    public let en: String
    public let vi: String

    public init(en: String, vi: String) {
        self.en = en
        self.vi = vi
    }

    public func text(for language: AppLanguage) -> String {
        switch language {
        case .en: return en
        case .vi: return vi
        }
    }
}
