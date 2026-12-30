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
                        selectedCode = codeAt(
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
        Canvas { context, _ in
            for row in 0..<gridH {
                for col in 0..<gridW {
                    let rect = CGRect(x: CGFloat(col) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
                    let fill: Color
                    if row < Int(borderRings) || col < Int(borderRings)
                        || row >= Int(borderRings) + Int(pattern.height)
                        || col >= Int(borderRings) + Int(pattern.width) {
                        fill = Color(white: 0.95)
                    } else {
                        let idx = (row - Int(borderRings)) * Int(pattern.width) + (col - Int(borderRings))
                        let ci = Int(pattern.cells[idx])
                        fill = ci < colors.count ? Color(hex: colors[ci].rgbHex) : .gray
                    }
                    context.fill(Path(rect), with: .color(fill))
                    if cell >= 6 {
                        context.stroke(Path(rect), with: .color(.black.opacity(0.12)), lineWidth: 0.5)
                    }
                }
            }
        }
        .drawingGroup(opaque: true)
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
        let center = CGPoint(x: contentW / 2, y: contentH / 2)
        var p = CGPoint(x: location.x - offset.width, y: location.y - offset.height)
        p = CGPoint(
            x: center.x + (p.x - center.x) / scale,
            y: center.y + (p.y - center.y) / scale
        )
        let col = Int(p.x / cell)
        let row = Int(p.y / cell)
        guard col >= Int(borderRings), row >= Int(borderRings),
              col < Int(borderRings) + Int(pattern.width),
              row < Int(borderRings) + Int(pattern.height) else { return nil }
        let idx = (row - Int(borderRings)) * Int(pattern.width) + (col - Int(borderRings))
        guard idx < pattern.cells.count else { return nil }
        let ci = Int(pattern.cells[idx])
        guard ci < colors.count else { return nil }
        return colors[ci].code
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 {
            s = s.map { String([$0, $0]) }.joined()
        }
        var rgb: UInt64 = 0
        Scanner(string: s).scanHexInt64(&rgb)
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}