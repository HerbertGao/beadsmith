import CoreGraphics
import Foundation

struct CropRect: Equatable {
    let x: Int
    let y: Int
    let width: Int
    let height: Int
}

enum CropGeometry {
    /// Largest axis-aligned crop frame with given aspect ratio inside the container (preview UI).
    static func cropFrameSize(maxWidth: CGFloat, maxHeight: CGFloat, aspect: Double) -> CGSize {
        let maxW = maxWidth
        let maxH = maxHeight
        var frameW = maxW
        var frameH = frameW / CGFloat(aspect)
        if frameH > maxH {
            frameH = maxH
            frameW = frameH * CGFloat(aspect)
        }
        return CGSize(width: frameW, height: frameH)
    }

    /// Matches Flutter `computeCropRect` (oriented-image space).
    static func computeCropRect(
        srcWidth: Int,
        srcHeight: Int,
        frameAspect: Double,
        zoom: Double,
        panX: Double = 0,
        panY: Double = 0,
        quarterTurns: Int = 0
    ) -> CropRect {
        let swap = abs(quarterTurns) % 2 == 1
        let imgW = swap ? srcHeight : srcWidth
        let imgH = swap ? srcWidth : srcHeight

        let coverW = min(Double(imgW), frameAspect * Double(imgH))
        let coverH = min(Double(imgH), Double(imgW) / frameAspect)

        let z = max(zoom, 1.0)
        let cropW = coverW / z
        let cropH = coverH / z

        let slackX = max(0, Double(imgW) - cropW)
        let slackY = max(0, Double(imgH) - cropH)
        let cx = slackX * 0.5 * (1.0 + panX.clamped(-1, 1))
        let cy = slackY * 0.5 * (1.0 + panY.clamped(-1, 1))

        var x = Int(cx.rounded())
        var y = Int(cy.rounded())
        var w = Int(cropW.rounded())
        var h = Int(cropH.rounded())
        if w < 1 { w = 1 }
        if h < 1 { h = 1 }
        if x + w > imgW { x = max(0, imgW - w) }
        if y + h > imgH { y = max(0, imgH - h) }
        return CropRect(x: x, y: y, width: w, height: h)
    }
}

private extension Double {
    func clamped(_ lo: Double, _ hi: Double) -> Double {
        min(hi, max(lo, self))
    }
}