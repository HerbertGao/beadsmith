import SwiftUI
import UIKit

struct CropView: View {
    @EnvironmentObject private var app: AppModel
    @State private var zoom: Double = 1
    @State private var pan: CGSize = .zero
    @State private var quarterTurns: Int = 0
    @State private var flipH: Bool = false
    @State private var aspect: Double = 1
    @State private var errorMessage: String?

    private let aspectOptions: [(String, Double)] = [
        ("1:1", 1),
        ("4:3", 4.0 / 3.0),
        ("3:4", 3.0 / 4.0),
        ("16:9", 16.0 / 9.0),
    ]

    var body: some View {
        VStack {
            if let data = app.pickedImageData, let ui = UIImage(data: data) {
                CropPreview(image: ui, aspect: aspect, zoom: $zoom, pan: $pan)
                    .frame(maxHeight: 420)
                    .padding()
                Picker("比例", selection: $aspect) {
                    ForEach(aspectOptions, id: \.1) { label, value in
                        Text(label).tag(value)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                HStack {
                    Button("左转") { quarterTurns = (quarterTurns + 3) % 4 }
                    Button("镜像") { flipH.toggle() }
                    Button("重置") {
                        zoom = 1
                        pan = .zero
                    }
                }
                .buttonStyle(.bordered)
            } else {
                ContentUnavailableView("无图片", systemImage: "photo")
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red).font(.footnote)
            }
        }
        .navigationTitle("裁剪")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完成") { confirmCrop() }
            }
        }
        .onAppear { aspect = app.cropAspect }
    }

    private func confirmCrop() {
        guard let data = app.pickedImageData, var image = UIImage(data: data) else { return }
        guard let cg = image.cgImage else {
            errorMessage = "无法读取图片"
            return
        }
        let srcW = cg.width
        let srcH = cg.height

        if quarterTurns != 0 {
            image = image.rotated(quarterTurns: quarterTurns) ?? image
        }
        if flipH, let flipped = image.withHorizontallyFlippedOrientation() {
            image = flipped
        }
        guard let oriented = image.cgImage else {
            errorMessage = "方向处理失败"
            return
        }

        let panNormX = pan.width == 0 ? 0 : min(1, max(-1, Double(pan.width / 120)))
        let panNormY = pan.height == 0 ? 0 : min(1, max(-1, Double(pan.height / 120)))
        let rect = CropGeometry.computeCropRect(
            srcWidth: srcW,
            srcHeight: srcH,
            frameAspect: aspect,
            zoom: zoom,
            panX: panNormX,
            panY: panNormY,
            quarterTurns: quarterTurns
        )
        guard let cropped = oriented.cropping(to: CGRect(
            x: rect.x, y: rect.y, width: rect.width, height: rect.height
        )) else {
            errorMessage = "裁剪失败"
            return
        }
        let out = UIImage(cgImage: cropped)
        guard let png = out.pngData() else {
            errorMessage = "编码失败"
            return
        }
        app.croppedImageData = png
        app.cropAspect = aspect
        app.path.append(.generate)
    }
}

private struct CropPreview: View {
    let image: UIImage
    let aspect: Double
    @Binding var zoom: Double
    @Binding var pan: CGSize

    var body: some View {
        GeometryReader { geo in
            let frameW = geo.size.width
            let frameH = frameW / aspect
            ZStack {
                Color.black.opacity(0.85)
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(zoom)
                    .offset(pan)
                    .frame(width: frameW, height: min(frameH, geo.size.height))
                    .clipped()
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.white.opacity(0.9), lineWidth: 2)
                    }
            }
            .gesture(
                DragGesture()
                    .onChanged { pan = $0.translation }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { zoom = max(1, $0) }
            )
        }
    }
}

private extension UIImage {
    func rotated(quarterTurns: Int) -> UIImage? {
        guard quarterTurns % 4 != 0 else { return self }
        let angle = CGFloat(quarterTurns) * .pi / 2
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            ctx.cgContext.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.cgContext.rotate(by: angle)
            draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
        }
    }
}