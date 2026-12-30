import SwiftUI

/// Bilingual strings for tabs, favorites, profile, and privacy. Other screens may stay Chinese until localized.
enum L10n {
    nonisolated static func t(_ key: Key, languageMode: AppLanguageMode) -> String {
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        return zh ? key.zh : key.en
    }

    enum Key {
        case tabCreate
        case tabFavorites
        case tabProfile
        case favoritesEmptyTitle
        case favoritesEmptySubtitle
        case goCreate
        case favorite
        case favoritedToast
        case saveToAlbum
        case deleteProjectTitle
        case deleteProjectMessage
        case delete
        case cancel
        case rename
        case exportToAlbum
        case newName
        case about
        case privacyPolicy
        case theme
        case language
        case themeSystem
        case themeLight
        case themeDark
        case langSystem
        case langZh
        case langEn
        case version
        case developer
        case paletteAttribution
        case followSystem
        case sectionAbout
        case sectionPreferences

        var zh: String {
            switch self {
            case .tabCreate: return "创作"
            case .tabFavorites: return "收藏"
            case .tabProfile: return "我的"
            case .favoritesEmptyTitle: return "还没有收藏的方案"
            case .favoritesEmptySubtitle: return "生成后点「收藏」即可保存到这里"
            case .goCreate: return "去创作"
            case .favorite: return "收藏"
            case .favoritedToast: return "已加入收藏"
            case .saveToAlbum: return "保存到相册"
            case .deleteProjectTitle: return "删除这个方案？"
            case .deleteProjectMessage: return "删除后无法恢复。"
            case .delete: return "删除"
            case .cancel: return "取消"
            case .rename: return "重命名"
            case .exportToAlbum: return "导出到相册"
            case .newName: return "名称"
            case .about: return "关于"
            case .privacyPolicy: return "隐私政策"
            case .theme: return "主题"
            case .language: return "语言"
            case .themeSystem: return "跟随系统"
            case .themeLight: return "浅色"
            case .themeDark: return "深色"
            case .langSystem: return "跟随系统"
            case .langZh: return "简体中文"
            case .langEn: return "English"
            case .version: return "版本"
            case .developer: return "开发者"
            case .paletteAttribution: return "内置拼豆色卡数据（MARD、Artkal、Hama、Perler、Nabbi、Yant 等）衍生自 MIT 许可的 maxcleme/beadcolors 项目，为社区近似测量值，仅供配色参考。"
            case .followSystem: return "跟随系统"
            case .sectionAbout: return "关于"
            case .sectionPreferences: return "偏好"
            }
        }

        var en: String {
            switch self {
            case .tabCreate: return "Create"
            case .tabFavorites: return "Favorites"
            case .tabProfile: return "Me"
            case .favoritesEmptyTitle: return "No saved patterns yet"
            case .favoritesEmptySubtitle: return "Tap Favorite after generating to save here"
            case .goCreate: return "Create"
            case .favorite: return "Favorite"
            case .favoritedToast: return "Added to favorites"
            case .saveToAlbum: return "Save to album"
            case .deleteProjectTitle: return "Delete this pattern?"
            case .deleteProjectMessage: return "This cannot be undone."
            case .delete: return "Delete"
            case .cancel: return "Cancel"
            case .rename: return "Rename"
            case .exportToAlbum: return "Export to album"
            case .newName: return "Name"
            case .about: return "About"
            case .privacyPolicy: return "Privacy"
            case .theme: return "Theme"
            case .language: return "Language"
            case .themeSystem: return "System"
            case .themeLight: return "Light"
            case .themeDark: return "Dark"
            case .langSystem: return "System"
            case .langZh: return "简体中文"
            case .langEn: return "English"
            case .version: return "Version"
            case .developer: return "Developer"
            case .paletteAttribution: return "Built-in bead palette data (MARD, Artkal, Hama, Perler, Nabbi, Yant, etc.) is derived from the MIT-licensed maxcleme/beadcolors project. Values are community measurements for color reference only."
            case .followSystem: return "System"
            case .sectionAbout: return "About"
            case .sectionPreferences: return "Preferences"
            }
        }
    }
}

private struct L10nPrefsKey: EnvironmentKey {
    static let defaultValue: AppPreferences? = nil
}

extension EnvironmentValues {
    var appPreferences: AppPreferences? {
        get { self[L10nPrefsKey.self] }
        set { self[L10nPrefsKey.self] = newValue }
    }
}

@MainActor
func l10n(_ key: L10n.Key, prefs: AppPreferences) -> String {
    L10n.t(key, languageMode: prefs.languageMode)
}