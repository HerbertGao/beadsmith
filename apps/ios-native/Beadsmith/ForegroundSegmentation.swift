import CoreImage
import UIKit
import Vision

enum ForegroundSegmentation {
    enum Error: Swift.Error {
        case noImage
        case noSubject
        case visionFailed(String)
    }

    /// Merges all foreground instances and returns an upright bitmap with alpha.
    static func removeBackground(from image: UIImage) throws -> UIImage {
        guard let cgImage = image.cgImage else { throw Error.noImage }

        let request = VNGenerateForegroundInstanceMaskRequest()
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        try handler.perform([request])

        guard let observation = request.results?.first as? VNInstanceMaskObservation else {
            throw Error.noSubject
        }
        let instances = observation.allInstances
        guard !instances.isEmpty else { throw Error.noSubject }

        let maskedBuffer = try observation.generateMaskedImage(
            ofInstances: instances,
            from: handler,
            croppedToInstancesExtent: false
        )

        let ciImage = CIImage(cvPixelBuffer: maskedBuffer)
        let context = CIContext(options: nil)
        let extent = ciImage.extent.isInfinite ? CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height) : ciImage.extent
        guard let outCg = context.createCGImage(ciImage, from: extent) else {
            throw Error.visionFailed("Couldn't render mask")
        }
        return UIImage(cgImage: outCg, scale: 1, orientation: .up)
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}