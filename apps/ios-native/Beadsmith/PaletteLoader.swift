import Foundation

enum PaletteLoader {
    static func loadJson(paletteId: String, languageMode: AppLanguageMode = .system) throws -> String {
        let info = resolvePaletteId(paletteId: paletteId)
        let url = Bundle.main.url(forResource: info.assetStem, withExtension: "json", subdirectory: "palettes")
        guard let url else {
            let message = L10n.paletteResourceMissing(stem: info.assetStem, languageMode: languageMode)
            throw NSError(domain: "Beadsmith", code: 1, userInfo: [
                NSLocalizedDescriptionKey: message
            ])
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    static func bundledPalettes() -> [PaletteInfo] {
        listBuiltinPalettes()
    }
}