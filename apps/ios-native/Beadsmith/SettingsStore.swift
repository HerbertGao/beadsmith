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
    private static let flutterPrefix = "flutter."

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

    private func string(forKey key: String) -> String? {
        defaults.string(forKey: key) ?? defaults.string(forKey: Self.flutterPrefix + key)
    }

    private func bool(forKey key: String) -> Bool? {
        if defaults.object(forKey: key) != nil { return defaults.bool(forKey: key) }
        if defaults.object(forKey: Self.flutterPrefix + key) != nil {
            return defaults.bool(forKey: Self.flutterPrefix + key)
        }
        return nil
    }

    private func integer(forKey key: String) -> Int? {
        if defaults.object(forKey: key) != nil { return defaults.integer(forKey: key) }
        if defaults.object(forKey: Self.flutterPrefix + key) != nil {
            return defaults.integer(forKey: Self.flutterPrefix + key)
        }
        return nil
    }

    func load() -> GenerateSettingsState {
        let base = GenerateSettingsState.defaults()
        return GenerateSettingsState(
            dto: normalizeSettings(settings: GenerateSettingsDto(
                paletteId: string(forKey: Key.paletteId) ?? base.paletteId,
                generator: GeneratorKind.fromStored(string(forKey: Key.generator)) ?? base.generator,
                limitColors: bool(forKey: Key.limitColors) ?? base.limitColors,
                maxColors: integer(forKey: Key.maxColors).map { UInt32($0) }.flatMap { $0 == 0 ? nil : $0 } ?? base.maxColors,
                despeckleOn: bool(forKey: Key.despeckleOn) ?? base.despeckleOn,
                despeckle: integer(forKey: Key.despeckle).map { UInt32($0) }.flatMap { $0 == 0 ? nil : $0 } ?? base.despeckle,
                width: integer(forKey: Key.width).map { UInt32($0) }.flatMap { $0 == 0 ? nil : $0 } ?? base.width,
                borderRings: UInt32(integer(forKey: Key.borderRings) ?? Int(base.borderRings))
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