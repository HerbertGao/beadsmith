import Foundation

struct GenerateSettingsState: Equatable {
    var paletteId: String
    var generator: GeneratorKind
    var limitColors: Bool
    var maxColors: UInt32
    var despeckleOn: Bool
    var despeckle: UInt32
    var width: UInt32
    var borderRings: UInt32

    static func defaults() -> GenerateSettingsState {
        let dto = defaultGenerateSettings()
        return GenerateSettingsState(dto: normalizeSettings(settings: dto))
    }

    init(dto: GenerateSettingsDto) {
        paletteId = dto.paletteId
        generator = dto.generator
        limitColors = dto.limitColors
        maxColors = dto.maxColors
        despeckleOn = dto.despeckleOn
        despeckle = dto.despeckle
        width = dto.width
        borderRings = dto.borderRings
    }

    func toDto() -> GenerateSettingsDto {
        GenerateSettingsDto(
            paletteId: paletteId,
            generator: generator,
            limitColors: limitColors,
            maxColors: maxColors,
            despeckleOn: despeckleOn,
            despeckle: despeckle,
            width: width,
            borderRings: borderRings
        )
    }
}

final class SettingsStore {
    private let defaults = UserDefaults.standard

    private enum Key {
        static let paletteId = "settings.paletteId"
        static let generator = "settings.generator"
        static let limitColors = "settings.limitColors"
        static let maxColors = "settings.maxColors"
        static let despeckleOn = "settings.despeckleOn"
        static let despeckle = "settings.despeckle"
        static let width = "settings.width"
        static let borderRings = "settings.borderRings"
    }

    func load() -> GenerateSettingsState {
        let base = GenerateSettingsState.defaults()
        return GenerateSettingsState(
            dto: normalizeSettings(settings: GenerateSettingsDto(
                paletteId: defaults.string(forKey: Key.paletteId) ?? base.paletteId,
                generator: GeneratorKind.fromStored(defaults.string(forKey: Key.generator)) ?? base.generator,
                limitColors: defaults.object(forKey: Key.limitColors) as? Bool ?? base.limitColors,
                maxColors: UInt32(defaults.integer(forKey: Key.maxColors)).nonZeroOr(base.maxColors),
                despeckleOn: defaults.object(forKey: Key.despeckleOn) as? Bool ?? base.despeckleOn,
                despeckle: UInt32(defaults.integer(forKey: Key.despeckle)).nonZeroOr(base.despeckle),
                width: UInt32(defaults.integer(forKey: Key.width)).nonZeroOr(base.width),
                borderRings: UInt32(defaults.integer(forKey: Key.borderRings))
            ))
        )
    }

    func save(_ state: GenerateSettingsState) {
        let normalized = GenerateSettingsState(dto: normalizeSettings(settings: state.toDto()))
        defaults.set(normalized.paletteId, forKey: Key.paletteId)
        defaults.set(normalized.generator.storedName, forKey: Key.generator)
        defaults.set(normalized.limitColors, forKey: Key.limitColors)
        defaults.set(Int(normalized.maxColors), forKey: Key.maxColors)
        defaults.set(normalized.despeckleOn, forKey: Key.despeckleOn)
        defaults.set(Int(normalized.despeckle), forKey: Key.despeckle)
        defaults.set(Int(normalized.width), forKey: Key.width)
        defaults.set(Int(normalized.borderRings), forKey: Key.borderRings)
    }
}

private extension UInt32 {
    func nonZeroOr(_ fallback: UInt32) -> UInt32 {
        self == 0 ? fallback : self
    }
}

private extension GeneratorKind {
    var storedName: String {
        switch self {
        case .staged: return "staged"
        case .gerstner: return "gerstner"
        }
    }

    static func fromStored(_ name: String?) -> GeneratorKind? {
        switch name {
        case "staged": return .staged
        case "gerstner": return .gerstner
        default: return nil
        }
    }
}