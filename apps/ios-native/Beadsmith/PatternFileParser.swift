import Foundation

enum PatternFileParser {
    private struct FileShape: Decodable {
        let brand: String
        let width: UInt32
        let height: UInt32
        let cells: [UInt16]
        let total: UInt32
        let stats: [StatShape]
    }

    private struct StatShape: Decodable {
        let code: String
        let name: String
        let count: UInt32
    }

    static func parse(patternJson: String) throws -> (BeadPatternDto, [ColorStatDto], String) {
        let data = Data(patternJson.utf8)
        let decoded = try JSONDecoder().decode(FileShape.self, from: data)
        let pattern = BeadPatternDto(
            width: decoded.width,
            height: decoded.height,
            cells: decoded.cells,
            cellEmpty: Array(repeating: false, count: decoded.cells.count)
        )
        let stats = decoded.stats.map { ColorStatDto(code: $0.code, name: $0.name, count: $0.count) }
        return (pattern, stats, decoded.brand)
    }

    static func parse(patternJsonData: Data, languageMode: AppLanguageMode = .system) throws -> (BeadPatternDto, [ColorStatDto], String) {
        guard let text = String(data: patternJsonData, encoding: .utf8) else {
            throw NSError(domain: "Beadsmith", code: 2, userInfo: [
                NSLocalizedDescriptionKey: L10n.patternJsonInvalid(languageMode: languageMode)
            ])
        }
        return try parse(patternJson: text)
    }
}