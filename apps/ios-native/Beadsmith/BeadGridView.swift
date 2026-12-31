import SwiftUI

struct BeadGridView: View {
    let pattern: BeadPatternDto
    let colors: [PaletteColorDto]
    let borderRings: UInt32
    @Binding var selectedCode: String?

    @State private var scale: CGFloat = 1
    @State private var scaleBase: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var offsetBase: CGSize = .zero

    private var cellCount: Int {
        Int(pattern.width) * Int(pattern.height)
    }

    var body: some View {
        vectorGrid
    }

    private var vectorGrid: some View {
        let gridW = Int(pattern.width) + 2 * Int(borderRings)
        let gridH = Int(pattern.height) + 2 * Int(borderRings)
        let minCell: CGFloat = cellCount > 40_000 ? 1 : 4
        return GeometryReader { geo in
            let cell = max(minCell, min(geo.size.width / CGFloat(gridW), geo.size.height / CGFloat(gridH)))
            let contentW = cell * CGFloat(gridW)
            let contentH = cell * CGFloat(gridH)
            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                gridCanvas(gridW: gridW, gridH: gridH, cell: cell)
                    .frame(width: contentW, height: contentH)
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(zoomGesture)
                    .simultaneousGesture(panGesture)
                    .onTapGesture(coordinateSpace: .local) { location in
                        handleTap(
                            location: location,
                            cell: cell,
                            scale: scale,
                            offset: offset,
                            contentW: contentW,
                            contentH: contentH,
                            gridW: gridW,
                            gridH: gridH
                        )
                    }
            }
        }
    }

    private var zoomGesture: some Gesture {
        MagnificationGesture()
            .onChanged { scale = max(0.5, scaleBase * $0) }
            .onEnded { _ in scaleBase = scale }
    }

    private var panGesture: some Gesture {
        DragGesture()
            .onChanged { offset = CGSize(width: offsetBase.width + $0.translation.width, height: offsetBase.height + $0.translation.height) }
            .onEnded { _ in offsetBase = offset }
    }

    private func gridCanvas(gridW: Int, gridH: Int, cell: CGFloat) -> some View {
        let checkerCell = max(4, min(cell, 12))
        return ZStack {
            BeadTransparencyCheckerboard(cell: checkerCell)
            Canvas { context, _ in
                for row in 0..<gridH {
                    for col in 0..<gridW {
                        let rect = CGRect(x: CGFloat(col) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
                        if row < Int(borderRings) || col < Int(borderRings)
                            || row >= Int(borderRings) + Int(pattern.height)
                            || col >= Int(borderRings) + Int(pattern.width) {
                            context.fill(Path(rect), with: .color(BeadColors.surfaceElevated))
                        } else {
                            let idx = (row - Int(borderRings)) * Int(pattern.width) + (col - Int(borderRings))
                            if pattern.isCellEmpty(at: idx) {
                                paintCheckerboard(in: rect, cell: checkerCell, context: &context)
                            } else {
                                let ci = Int(pattern.cells[idx])
                                let fill = ci < colors.count ? Color(beadHex: colors[ci].rgbHex) : Color.gray
                                context.fill(Path(rect), with: .color(fill))
                            }
                        }
                        if cell >= 6 {
                            context.stroke(Path(rect), with: .color(.black.opacity(0.12)), lineWidth: 0.5)
                        }
                    }
                }
            }
        }
        .drawingGroup(opaque: true)
    }

    private func paintCheckerboard(in rect: CGRect, cell: CGFloat, context: inout GraphicsContext) {
        let cols = max(1, Int(ceil(rect.width / cell)))
        let rows = max(1, Int(ceil(rect.height / cell)))
        for row in 0..<rows {
            for col in 0..<cols {
                let tile = CGRect(
                    x: rect.minX + CGFloat(col) * cell,
                    y: rect.minY + CGFloat(row) * cell,
                    width: min(cell, rect.maxX - (rect.minX + CGFloat(col) * cell)),
                    height: min(cell, rect.maxY - (rect.minY + CGFloat(row) * cell))
                )
                let light = (row + col).isMultiple(of: 2)
                context.fill(
                    Path(tile),
                    with: .color(light ? BeadColors.checkerLight : BeadColors.checkerDark)
                )
            }
        }
    }

    private func handleTap(
        location: CGPoint,
        cell: CGFloat,
        scale: CGFloat,
        offset: CGSize,
        contentW: CGFloat,
        contentH: CGFloat,
        gridW: Int,
        gridH: Int
    ) {
        if let code = codeAt(
            location: location,
            cell: cell,
            scale: scale,
            offset: offset,
            contentW: contentW,
            contentH: contentH,
            gridW: gridW,
            gridH: gridH
        ) {
            selectedCode = code
        } else if patternIndexAt(
            location: location,
            cell: cell,
            scale: scale,
            contentW: contentW,
            contentH: contentH,
            gridW: gridW,
            gridH: gridH
        ).map({ pattern.isCellEmpty(at: $0) }) == true {
            selectedCode = nil
        }
    }

    private func patternIndexAt(
        location: CGPoint,
        cell: CGFloat,
        scale: CGFloat,
        contentW: CGFloat,
        contentH: CGFloat,
        gridW: Int,
        gridH: Int
    ) -> Int? {
        let center = CGPoint(x: contentW / 2, y: contentH / 2)
        let p = CGPoint(
            x: center.x + (location.x - center.x) / scale,
            y: center.y + (location.y - center.y) / scale
        )
        let col = Int(p.x / cell)
        let row = Int(p.y / cell)
        guard col >= Int(borderRings), row >= Int(borderRings),
              col < Int(borderRings) + Int(pattern.width),
              row < Int(borderRings) + Int(pattern.height) else { return nil }
        let idx = (row - Int(borderRings)) * Int(pattern.width) + (col - Int(borderRings))
        guard idx < pattern.cells.count else { return nil }
        return idx
    }

    private func codeAt(
        location: CGPoint,
        cell: CGFloat,
        scale: CGFloat,
        offset: CGSize,
        contentW: CGFloat,
        contentH: CGFloat,
        gridW: Int,
        gridH: Int
    ) -> String? {
        // `.local` taps are already in the transformed view’s space; only undo scale (center anchor).
        let center = CGPoint(x: contentW / 2, y: contentH / 2)
        let p = CGPoint(
            x: center.x + (location.x - center.x) / scale,
            y: center.y + (location.y - center.y) / scale
        )
        let col = Int(p.x / cell)
        let row = Int(p.y / cell)
        guard col >= Int(borderRings), row >= Int(borderRings),
              col < Int(borderRings) + Int(pattern.width),
              row < Int(borderRings) + Int(pattern.height) else { return nil }
        let idx = (row - Int(borderRings)) * Int(pattern.width) + (col - Int(borderRings))
        guard idx < pattern.cells.count else { return nil }
        if pattern.isCellEmpty(at: idx) { return nil }
        let ci = Int(pattern.cells[idx])
        guard ci < colors.count else { return nil }
        return colors[ci].code
    }
}