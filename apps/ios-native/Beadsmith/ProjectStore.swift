import Foundation

struct ProjectMeta: Codable, Equatable {
    var id: String
    var name: String
    var createdAt: Date
    var width: UInt32
    var height: UInt32
    var paletteId: String
    var paletteName: String
    var colorCount: Int
    var borderRings: UInt32
    var summary: String
}

struct ProjectSummary: Identifiable, Equatable, Hashable {
    let id: String
    var name: String
    let createdAt: Date
    let width: UInt32
    let height: UInt32
    let previewFileURL: URL
}

@MainActor
final class ProjectStore: ObservableObject {
    @Published private(set) var projects: [ProjectSummary] = []

    private let fileManager = FileManager.default

    private var projectsRoot: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("projects", isDirectory: true)
    }

    func reload() {
        projects = scanProjects().sorted { $0.createdAt > $1.createdAt }
    }

    func projectDirectory(id: String) -> URL {
        projectsRoot.appendingPathComponent(id, isDirectory: true)
    }

    func saveFavorite(
        from result: GenerationResult,
        paletteId: String,
        paletteName: String,
        languageMode: AppLanguageMode,
        name: String?
    ) throws -> String {
        try fileManager.createDirectory(at: projectsRoot, withIntermediateDirectories: true)
        let id = UUID().uuidString.lowercased()
        let tmp = projectsRoot.appendingPathComponent(".tmp-\(id)", isDirectory: true)
        let final = projectDirectory(id: id)
        if fileManager.fileExists(atPath: tmp.path) {
            try fileManager.removeItem(at: tmp)
        }
        try fileManager.createDirectory(at: tmp, withIntermediateDirectories: true)

        let patternJson = result.output.patternJson
        let stats = result.output.stats
        let meta = ProjectMeta(
            id: id,
            name: name ?? defaultName(languageMode: languageMode),
            createdAt: Date(),
            width: result.output.pattern.width,
            height: result.output.pattern.height,
            paletteId: paletteId,
            paletteName: paletteName,
            colorCount: stats.count,
            borderRings: result.borderRings,
            summary: result.output.summary
        )

        try patternJson.write(to: tmp.appendingPathComponent("pattern.json"), atomically: true, encoding: .utf8)
        try result.paletteJson.write(to: tmp.appendingPathComponent("palette.json"), atomically: true, encoding: .utf8)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let metaData = try encoder.encode(meta)
        try metaData.write(to: tmp.appendingPathComponent("meta.json"), options: .atomic)
        try result.output.previewPng.write(to: tmp.appendingPathComponent("preview.png"), options: .atomic)
        try result.output.gridPng.write(to: tmp.appendingPathComponent("grid.png"), options: .atomic)

        if fileManager.fileExists(atPath: final.path) {
            try fileManager.removeItem(at: final)
        }
        try fileManager.moveItem(at: tmp, to: final)
        reload()
        return id
    }

    func loadGenerationResult(id: String, languageMode: AppLanguageMode = .system) throws -> GenerationResult {
        let dir = projectDirectory(id: id)
        let meta = try loadMeta(in: dir)
        let patternData = try Data(contentsOf: dir.appendingPathComponent("pattern.json"))
        let patternText = String(decoding: patternData, as: UTF8.self)
        let (pattern, stats, brand) = try PatternFileParser.parse(patternJson: patternText)
        let paletteJson = try String(contentsOf: dir.appendingPathComponent("palette.json"), encoding: .utf8)
        let previewPng = try Data(contentsOf: dir.appendingPathComponent("preview.png"))
        let gridPng = try Data(contentsOf: dir.appendingPathComponent("grid.png"))
        let output = GenerateOutputDto(
            pattern: pattern,
            stats: stats,
            summary: meta.summary,
            brand: brand,
            previewPng: previewPng,
            gridPng: gridPng,
            patternJson: patternText
        )
        return GenerationResult(output: output, paletteJson: paletteJson, borderRings: meta.borderRings)
    }

    func rename(id: String, name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let dir = projectDirectory(id: id)
        var meta = try loadMeta(in: dir)
        meta.name = trimmed
        try writeMeta(meta, in: dir)
        reload()
    }

    func delete(id: String) throws {
        let dir = projectDirectory(id: id)
        if fileManager.fileExists(atPath: dir.path) {
            try fileManager.removeItem(at: dir)
        }
        reload()
    }

    func gridPngData(id: String) throws -> Data {
        try Data(contentsOf: projectDirectory(id: id).appendingPathComponent("grid.png"))
    }

    private func defaultName(languageMode: AppLanguageMode) -> String {
        let formatter = DateFormatter()
        let date = Date()
        if AppLanguageResolution.usesChineseUI(languageMode) {
            formatter.locale = Locale(identifier: "zh-Hans")
            formatter.dateFormat = "M月d日 HH:mm"
            return "方案 \(formatter.string(from: date))"
        }
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, HH:mm"
        return "Pattern \(formatter.string(from: date))"
    }

    private func scanProjects() -> [ProjectSummary] {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: projectsRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        var list: [ProjectSummary] = []
        for url in entries {
            let name = url.lastPathComponent
            if name.hasPrefix(".tmp-") { continue }
            var isDir: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else { continue }
            guard let meta = try? loadMeta(in: url) else { continue }
            let preview = url.appendingPathComponent("preview.png")
            guard fileManager.fileExists(atPath: preview.path) else { continue }
            list.append(ProjectSummary(
                id: meta.id,
                name: meta.name,
                createdAt: meta.createdAt,
                width: meta.width,
                height: meta.height,
                previewFileURL: preview
            ))
        }
        return list
    }

    private func loadMeta(in dir: URL) throws -> ProjectMeta {
        let data = try Data(contentsOf: dir.appendingPathComponent("meta.json"))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ProjectMeta.self, from: data)
    }

    private func writeMeta(_ meta: ProjectMeta, in dir: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(meta)
        try data.write(to: dir.appendingPathComponent("meta.json"), options: .atomic)
    }
}