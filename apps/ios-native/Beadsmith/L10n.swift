import SwiftUI

/// Bilingual UI strings (Simplified Chinese / English) keyed by `AppLanguageMode`.
enum L10n {
    nonisolated static func t(_ key: Key, languageMode: AppLanguageMode) -> String {
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        return zh ? key.zh : key.en
    }

    nonisolated static func locale(for languageMode: AppLanguageMode) -> Locale {
        switch languageMode {
        case .system:
            return Locale.current
        case .zhHans:
            return Locale(identifier: "zh-Hans")
        case .english:
            return Locale(identifier: "en")
        }
    }

    // MARK: - Formatted counts & dimensions

    nonisolated static func beadCount(_ count: Int, languageMode: AppLanguageMode, prefixTotal: Bool = false) -> String {
        let n = beadFormattedCount(count, languageMode: languageMode)
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        if zh {
            if prefixTotal { return "共 \(n) 颗" }
            return "\(n) 颗"
        }
        if count == 1 { return prefixTotal ? "1 bead total" : "1 bead" }
        return prefixTotal ? "\(n) beads total" : "\(n) beads"
    }

    nonisolated static func colorTypeCount(_ count: Int, languageMode: AppLanguageMode) -> String {
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        if zh { return "\(count) 种颜色" }
        if count == 1 { return "1 color" }
        return "\(count) colors"
    }

    nonisolated static func sizeDimensionsLine(
        widthText: String,
        heightText: String,
        totalBeads: Int?,
        languageMode: AppLanguageMode
    ) -> String {
        let w = widthText.isEmpty ? "—" : widthText
        let h = heightText.isEmpty ? "—" : heightText
        let dims = "\(w) × \(h)"
        guard let total = totalBeads else { return dims }
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        let countPart = beadCount(total, languageMode: languageMode, prefixTotal: zh)
        return zh ? "\(dims) · \(countPart)" : "\(dims) · \(countPart)"
    }

    nonisolated static func aspectRatioLabel(_ ratio: Double, languageMode: AppLanguageMode) -> String {
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        let locale = locale(for: languageMode)
        let prefix = zh ? "比例" : "Aspect"
        if abs(ratio - 1) < 0.05 { return "\(prefix) 1:1" }
        if ratio > 1 {
            return String(format: "\(prefix) %.2f:1", locale: locale, ratio)
        }
        return String(format: "\(prefix) 1:%.2f", locale: locale, 1 / ratio)
    }

    nonisolated static func borderRingsHelper(max: Int, languageMode: AppLanguageMode) -> String {
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        if zh {
            return "新图案默认空白边框层数，0–\(max)"
        }
        return "Default blank border rings for new patterns, 0–\(max)"
    }

    nonisolated static func paletteResourceMissing(stem: String, languageMode: AppLanguageMode) -> String {
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        if zh { return "未找到色板资源 \(stem).json" }
        return "Palette resource not found: \(stem).json"
    }

    nonisolated static func patternJsonInvalid(languageMode: AppLanguageMode) -> String {
        let zh = AppLanguageResolution.usesChineseUI(languageMode)
        return zh ? "pattern.json 编码无效" : "Invalid pattern.json encoding"
    }

    nonisolated static func generatorModeCaption(_ kind: GeneratorKind, languageMode: AppLanguageMode) -> String {
        switch kind {
        case .staged:
            return t(.modeStagedCaption, languageMode: languageMode)
        case .gerstner:
            return t(.modeGerstnerCaption, languageMode: languageMode)
        }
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

        case homeTitle
        case homeSubtitle
        case homePickFromAlbum
        case workflowPick
        case workflowCrop
        case workflowPattern

        case cropTitle
        case cropConfirm
        case cropRotateLeft
        case cropMirror
        case cropReset
        case cropCannotReadTitle
        case cropCannotReadDescription
        case cropLoading
        case cropNoImage
        case cropErrorRead
        case cropErrorCrop
        case cropErrorEncode
        case cropRemoveBackground
        case cropRestoreOriginal
        case cropRemovingBackground
        case cropNoSubjectFound

        case generateTitle
        case croppedLabel
        case sizeSectionTitle
        case widthBeads
        case heightBeads
        case paletteLabel
        case selectPaletteTitle
        case modeSectionTitle
        case modePickerAccessibility
        case modeStaged
        case modeStagedCaption
        case modeGerstnerCaption
        case optionsSectionTitle
        case limitColors
        case maxColors
        case despeckle
        case despeckleCaption
        case despeckleThreshold
        case borderRingsTitle
        case generating
        case generatePattern
        case errorNoCrop
        case errorInvalidSize
        case errorMaxColors
        case errorDespeckle

        case resultTitle
        case cannotOpen
        case noResult
        case copySummary
        case moreActions
        case alertNotice
        case alertOK
        case borderLabel
        case colorStats
        case done
        case summaryCopied
        case photoPermissionRequired
        case savedToAlbum
        case saveFailed
        case exportFailed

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

            case .homeTitle: return "拼豆匠"
            case .homeSubtitle: return "把照片变成可制作的拼豆图纸"
            case .homePickFromAlbum: return "从相册选择"
            case .workflowPick: return "选图"
            case .workflowCrop: return "裁剪"
            case .workflowPattern: return "出图纸"

            case .cropTitle: return "裁剪"
            case .cropConfirm: return "确认裁剪"
            case .cropRotateLeft: return "左转"
            case .cropMirror: return "镜像"
            case .cropReset: return "重置"
            case .cropCannotReadTitle: return "无法读取图片"
            case .cropCannotReadDescription: return "请返回重新选择一张照片"
            case .cropLoading: return "加载图片…"
            case .cropNoImage: return "无图片"
            case .cropErrorRead: return "无法读取图片"
            case .cropErrorCrop: return "裁剪失败"
            case .cropErrorEncode: return "编码失败"
            case .cropRemoveBackground: return "去背景"
            case .cropRestoreOriginal: return "恢复原图"
            case .cropRemovingBackground: return "正在抠图…"
            case .cropNoSubjectFound: return "未识别到主体，已保留原图"

            case .generateTitle: return "设置"
            case .croppedLabel: return "已裁剪"
            case .sizeSectionTitle: return "尺寸（珠数）"
            case .widthBeads: return "宽 (豆)"
            case .heightBeads: return "高 (豆)"
            case .paletteLabel: return "色卡"
            case .selectPaletteTitle: return "选择色卡"
            case .modeSectionTitle: return "生成模式"
            case .modePickerAccessibility: return "模式"
            case .modeStaged: return "常规"
            case .modeStagedCaption:
                return "裁剪 → 缩放 → 逐格匹配色卡（分阶段，默认）。适合扁平与插画；目标珠数可大于裁剪图。"
            case .modeGerstnerCaption:
                return "裁剪后以超像素分到珠格，再 Oklab 贴合色卡。更保照片细节；裁剪图宽高须 ≥ 目标珠数（不可放大）。"
            case .optionsSectionTitle: return "选项"
            case .limitColors: return "限制颜色数"
            case .maxColors: return "最大颜色数"
            case .despeckle: return "去斑"
            case .despeckleCaption:
                return "合并零散的小色点，让图纸更干净。"
            case .despeckleThreshold: return "阈值（豆）"
            case .borderRingsTitle: return "边框圈"
            case .generating: return "生成中…"
            case .generatePattern: return "生成"
            case .errorNoCrop: return "没有裁剪后的图片，请返回重新选图"
            case .errorInvalidSize: return "请输入有效的宽和高"
            case .errorMaxColors: return "开了「限制颜色数」请填一个有效数值"
            case .errorDespeckle: return "开了「去斑」请填一个有效阈值"

            case .resultTitle: return "结果"
            case .cannotOpen: return "无法打开"
            case .noResult: return "没有结果"
            case .copySummary: return "复制汇总"
            case .moreActions: return "更多操作"
            case .alertNotice: return "提示"
            case .alertOK: return "好"
            case .borderLabel: return "边框"
            case .colorStats: return "颜色统计"
            case .done: return "完成"
            case .summaryCopied: return "已复制汇总"
            case .photoPermissionRequired: return "相册权限被拒绝，请在系统设置中允许访问"
            case .savedToAlbum: return "已保存到相册"
            case .saveFailed: return "保存失败"
            case .exportFailed: return "导出失败"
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

            case .homeTitle: return "Beadsmith"
            case .homeSubtitle: return "Turn a photo into a bead pattern you can actually make"
            case .homePickFromAlbum: return "Pick from album"
            case .workflowPick: return "Pick"
            case .workflowCrop: return "Crop"
            case .workflowPattern: return "Pattern"

            case .cropTitle: return "Crop"
            case .cropConfirm: return "Confirm crop"
            case .cropRotateLeft: return "Rotate"
            case .cropMirror: return "Flip"
            case .cropReset: return "Reset"
            case .cropCannotReadTitle: return "Can't read this image"
            case .cropCannotReadDescription: return "Go back and pick another photo."
            case .cropLoading: return "Loading image…"
            case .cropNoImage: return "No image"
            case .cropErrorRead: return "Can't read this image."
            case .cropErrorCrop: return "Crop failed."
            case .cropErrorEncode: return "Couldn't encode the image."
            case .cropRemoveBackground: return "Remove background"
            case .cropRestoreOriginal: return "Restore original"
            case .cropRemovingBackground: return "Removing background…"
            case .cropNoSubjectFound: return "No subject found — kept the original."

            case .generateTitle: return "Settings"
            case .croppedLabel: return "Cropped"
            case .sizeSectionTitle: return "Size (beads)"
            case .widthBeads: return "Width (beads)"
            case .heightBeads: return "Height (beads)"
            case .paletteLabel: return "Palette"
            case .selectPaletteTitle: return "Choose palette"
            case .modeSectionTitle: return "Generation mode"
            case .modePickerAccessibility: return "Mode"
            case .modeStaged: return "Standard"
            case .modeStagedCaption:
                return "Staged path (default): resize the crop to the bead grid, then palette-match each cell. Best for flat art; the target grid can be larger than the crop."
            case .modeGerstnerCaption:
                return "Gerstner: deterministic superpixels partition the photo into the grid, then Oklab palette snap. Keeps more photo detail; cropped size must be ≥ the target grid (no upscaling)."
            case .optionsSectionTitle: return "Options"
            case .limitColors: return "Limit colors"
            case .maxColors: return "Max colors"
            case .despeckle: return "Despeckle"
            case .despeckleCaption:
                return "Merges small stray specks for a cleaner pattern."
            case .despeckleThreshold: return "Threshold (beads)"
            case .borderRingsTitle: return "Border rings"
            case .generating: return "Generating…"
            case .generatePattern: return "Generate"
            case .errorNoCrop: return "No cropped image. Go back and pick one again."
            case .errorInvalidSize: return "Enter a valid width and height"
            case .errorMaxColors: return "\"Limit colors\" is on — enter a valid number"
            case .errorDespeckle: return "\"Despeckle\" is on — enter a valid threshold"

            case .resultTitle: return "Result"
            case .cannotOpen: return "Couldn't open"
            case .noResult: return "No result"
            case .copySummary: return "Copy summary"
            case .moreActions: return "More actions"
            case .alertNotice: return "Notice"
            case .alertOK: return "OK"
            case .borderLabel: return "Border"
            case .colorStats: return "Color breakdown"
            case .done: return "Done"
            case .summaryCopied: return "Summary copied"
            case .photoPermissionRequired: return "Photo library access denied. Allow it in Settings."
            case .savedToAlbum: return "Saved to album"
            case .saveFailed: return "Save failed"
            case .exportFailed: return "Export failed"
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