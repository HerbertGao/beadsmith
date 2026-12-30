import SwiftUI

enum AppThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
}

enum AppLanguageMode: String, CaseIterable, Identifiable {
    case system
    case zhHans = "zh-Hans"
    case english = "en"

    var id: String { rawValue }
}

enum AppLanguageResolution {
  nonisolated static func usesChineseUI(_ mode: AppLanguageMode) -> Bool {
        switch mode {
        case .zhHans: return true
        case .english: return false
        case .system:
            let lang = Locale.current.language.languageCode?.identifier ?? "en"
            return lang.hasPrefix("zh")
        }
    }
}

@MainActor
final class AppPreferences: ObservableObject {
    @Published var themeMode: AppThemeMode {
        didSet { defaults.set(themeMode.rawValue, forKey: Key.theme) }
    }
    @Published var languageMode: AppLanguageMode {
        didSet { defaults.set(languageMode.rawValue, forKey: Key.language) }
    }

    private let defaults = UserDefaults.standard

    private enum Key {
        static let theme = "app.themeMode"
        static let language = "app.languageMode"
    }

    init() {
        let storedTheme = defaults.string(forKey: Key.theme).flatMap(AppThemeMode.init(rawValue:))
        themeMode = storedTheme ?? .system
        let storedLang = defaults.string(forKey: Key.language).flatMap(AppLanguageMode.init(rawValue:))
        languageMode = storedLang ?? .system
    }

    var preferredColorScheme: ColorScheme? {
        switch themeMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var effectiveLocale: Locale {
        switch languageMode {
        case .system:
            return Locale.current
        case .zhHans:
            return Locale(identifier: "zh-Hans")
        case .english:
            return Locale(identifier: "en")
        }
    }

    var usesChineseUI: Bool {
        AppLanguageResolution.usesChineseUI(languageMode)
    }
}