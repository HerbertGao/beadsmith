import Foundation

enum PatternService {
    static func generate(
        imageData: Data,
        paletteJson: String,
        width: UInt32,
        height: UInt32,
        limitColors: Bool,
        maxColorsField: UInt32?,
        despeckleOn: Bool,
        despeckleField: UInt32?,
        generator: GeneratorKind
    ) throws -> GenerateOutputDto {
        let maxColors: UInt32? = limitColors ? maxColorsField : nil
        let despeckle: UInt32? = despeckleOn ? despeckleField : nil
        return try generatePattern(
            imageBytes: [UInt8](imageData),
            paletteJson: paletteJson,
            width: width,
            height: height,
            maxColors: maxColors,
            despeckle: despeckle,
            generator: generator
        )
    }
}