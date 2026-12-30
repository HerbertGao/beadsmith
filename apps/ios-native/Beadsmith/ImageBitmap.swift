import UIKit

extension UIImage {
    /// Renders the image into an `.up` bitmap so `cgImage` pixels match what the user sees.
    func normalizedBitmap() -> UIImage? {
        guard cgImage != nil else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let pixelSize: CGSize
        if let cg = cgImage {
            switch imageOrientation {
            case .left, .right, .leftMirrored, .rightMirrored:
                pixelSize = CGSize(width: cg.height, height: cg.width)
            default:
                pixelSize = CGSize(width: cg.width, height: cg.height)
            }
        } else {
            pixelSize = size
        }
        return UIGraphicsImageRenderer(size: pixelSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: pixelSize))
        }
    }

    func bitmapRotated(quarterTurns: Int) -> UIImage? {
        let turns = ((quarterTurns % 4) + 4) % 4
        guard turns != 0, let cg = cgImage else { return self }
        let swap = turns % 2 == 1
        let outW = swap ? cg.height : cg.width
        let outH = swap ? cg.width : cg.height
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: outW, height: outH), format: format).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: CGFloat(outW) / 2, y: CGFloat(outH) / 2)
            g.rotate(by: CGFloat(turns) * .pi / 2)
            g.translateBy(x: -CGFloat(cg.width) / 2, y: -CGFloat(cg.height) / 2)
            g.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        }
    }

    func bitmapFlippedHorizontally() -> UIImage? {
        guard let cg = cgImage else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: cg.width, height: cg.height), format: format).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: CGFloat(cg.width), y: 0)
            g.scaleBy(x: -1, y: 1)
            g.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        }
    }
}