import Foundation

enum PatternFileParser {
    private enum CellValue: Decodable {
        case filled(UInt16)
        case empty

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if container.decodeNil() {
                self = .empty
            } else {
                self = .filled(try container.decode(UInt16.self))
            }
        }
    }

    private struct FileShape: Decodable {
        let brand: String
        let width: UInt32
        let height: UInt32
        let cells: [CellValue]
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
        var cells = [UInt16]()
        var cellEmpty = [Bool]()
        cells.reserveCapacity(decoded.cells.count)
        cellEmpty.reserveCapacity(decoded.cells.count)
        for cell in decoded.cells {
            switch cell {
            case .filled(let idx):
                cells.append(idx)
                cellEmpty.append(false)
            case .empty:
                cells.append(0)
                cellEmpty.append(true)
            }
        }
        let pattern = BeadPatternDto(
            width: decoded.width,
            height: decoded.height,
            cells: cells,
            cellEmpty: cellEmpty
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