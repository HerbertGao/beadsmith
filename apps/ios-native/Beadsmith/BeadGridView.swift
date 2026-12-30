import SwiftUI

struct BeadGridView: View {
    let pattern: BeadPatternDto
    let colors: [PaletteColorDto]
    let borderRings: UInt32
    @Binding var selectedCode: String?

    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero

    var body: some View {
        let gridW = Int(pattern.width) + 2 * Int(borderRings)
        let gridH = Int(pattern.height) + 2 * Int(borderRings)
        GeometryReader { geo in
            let cell = max(4, min(geo.size.width / CGFloat(gridW), geo.size.height / CGFloat(gridH)))
            let contentW = cell * CGFloat(gridW)
            let contentH = cell * CGFloat(gridH)
            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                Canvas { context, _ in
                    for row in 0..<gridH {
                        for col in 0..<gridW {
                            let x = CGFloat(col) * cell
                            let y = CGFloat(row) * cell
                            let rect = CGRect(x: x, y: y, width: cell, height: cell)
                            let fill: Color
                            if row < Int(borderRings) || col < Int(borderRings)
                                || row >= Int(borderRings) + Int(pattern.height)
                                || col >= Int(borderRings) + Int(pattern.width) {
                                fill = Color(white: 0.95)
                            } else {
                                let idx = (row - Int(borderRings)) * Int(pattern.width)
                                    + (col - Int(borderRings))
                                let ci = Int(pattern.cells[idx])
                                fill = Color(hex: colors[ci].rgbHex)
                            }
                            context.fill(Path(rect), with: .color(fill))
                            context.stroke(Path(rect), with: .color(.black.opacity(0.15)), lineWidth: 0.5)
                        }
                    }
                }
                .frame(width: contentW * scale, height: contentH * scale)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { scale = max(0.5, $0) }
                )
                .simultaneousGesture(
                    DragGesture().onChanged { offset = $0.translation }
                )
                .onTapGesture { location in
                    selectedCode = codeAt(location: location, cell: cell * scale, gridW: gridW, gridH: gridH)
                }
            }
        }
    }

    private func codeAt(location: CGPoint, cell: CGFloat, gridW: Int, gridH: Int) -> String? {
        let col = Int(location.x / cell)
        let row = Int(location.y / cell)
        guard col >= Int(borderRings), row >= Int(borderRings),
              col < Int(borderRings) + Int(pattern.width),
              row < Int(borderRings) + Int(pattern.height) else { return nil }
        let idx = (row - Int(borderRings)) * Int(pattern.width) + (col - Int(borderRings))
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