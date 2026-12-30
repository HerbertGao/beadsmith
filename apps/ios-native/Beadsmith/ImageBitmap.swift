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
        guard turns != 0 else { return self }
        let inW = size.width
        let inH = size.height
        let swap = turns % 2 == 1
        let outW = swap ? inH : inW
        let outH = swap ? inW : inH
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: outW, height: outH), format: format).image { _ in
            let context = UIGraphicsGetCurrentContext()
            context?.translateBy(x: outW / 2, y: outH / 2)
            context?.rotate(by: CGFloat(turns) * .pi / 2)
            context?.translateBy(x: -inW / 2, y: -inH / 2)
            draw(in: CGRect(x: 0, y: 0, width: inW, height: inH))
        }
    }

    func bitmapFlippedHorizontally() -> UIImage? {
        guard cgImage != nil else { return nil }
        let w = size.width
        let h = size.height
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { _ in
            let context = UIGraphicsGetCurrentContext()
            context?.translateBy(x: w, y: 0)
            context?.scaleBy(x: -1, y: 1)
            draw(in: CGRect(x: 0, y: 0, width: w, height: h))
        }
    }
}