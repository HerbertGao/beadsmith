import Foundation

enum PaletteLoader {
    static func loadJson(paletteId: String) throws -> String {
        let info = resolvePaletteId(paletteId: paletteId)
        let url = Bundle.main.url(forResource: info.assetStem, withExtension: "json", subdirectory: "palettes")
        guard let url else {
            throw NSError(domain: "Beadsmith", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "未找到色板资源 \(info.assetStem).json"
            ])
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    static func bundledPalettes() -> [PaletteInfo] {
        listBuiltinPalettes()
    }
}