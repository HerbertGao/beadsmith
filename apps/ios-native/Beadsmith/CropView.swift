import SwiftUI
import UIKit

struct CropView: View {
    @EnvironmentObject private var app: AppModel
    @State private var zoom: Double = 1
    @State private var pan: CGSize = .zero
    @State private var zoomBase: Double = 1
    @State private var panBase: CGSize = .zero
    @State private var quarterTurns: Int = 0
    @State private var flipH: Bool = false
    @State private var aspect: Double = 1
    @State private var errorMessage: String?
    @State private var previewImage: UIImage?
    @State private var trackedImageData: Data?

    private let aspectOptions: [(String, Double)] = [
        ("1:1", 1),
        ("4:3", 4.0 / 3.0),
        ("3:4", 3.0 / 4.0),
        ("16:9", 16.0 / 9.0),
    ]

    var body: some View {
        VStack {
            if let previewImage {
                CropPreview(image: previewImage, aspect: aspect, zoom: zoom, pan: pan, zoomBase: $zoomBase, panBase: $panBase, zoomOut: $zoom, panOut: $pan)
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
                    Button("重置") { resetFraming() }
                }
                .buttonStyle(.bordered)
            } else if app.pickedImageData != nil {
                ProgressView("加载图片…")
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
        .onAppear { syncImageSession() }
        .onChange(of: app.pickedImageData) { _, _ in syncImageSession() }
        .onChange(of: quarterTurns) { _, _ in refreshPreviewImage() }
        .onChange(of: flipH) { _, _ in refreshPreviewImage() }
    }

    private func syncImageSession() {
        guard let data = app.pickedImageData else {
            previewImage = nil
            trackedImageData = nil
            return
        }
        if trackedImageData != data {
            trackedImageData = data
            aspect = 1.0
            resetFraming()
        }
        refreshPreviewImage()
    }

    private func resetFraming() {
        zoom = 1
        pan = .zero
        zoomBase = 1
        panBase = .zero
        quarterTurns = 0
        flipH = false
        refreshPreviewImage()
    }

    private func refreshPreviewImage() {
        guard let data = app.pickedImageData, let raw = UIImage(data: data) else {
            previewImage = nil
            return
        }
        var img = raw.normalizedBitmap() ?? raw
        if quarterTurns != 0 {
            img = img.bitmapRotated(quarterTurns: quarterTurns) ?? img
        }
        if flipH {
            img = img.bitmapFlippedHorizontally() ?? img
        }
        previewImage = img
    }

    private func confirmCrop() {
        guard let oriented = previewImage, let cg = oriented.cgImage else {
            errorMessage = "无法读取图片"
            return
        }

        let panNormX = pan.width == 0 ? 0 : min(1, max(-1, Double(pan.width / 120)))
        let panNormY = pan.height == 0 ? 0 : min(1, max(-1, Double(pan.height / 120)))
        let rect = CropGeometry.computeCropRect(
            srcWidth: cg.width,
            srcHeight: cg.height,
            frameAspect: aspect,
            zoom: zoom,
            panX: panNormX,
            panY: panNormY,
            quarterTurns: 0
        )
        guard let cropped = cg.cropping(to: CGRect(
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
    let zoom: Double
    let pan: CGSize
    @Binding var zoomBase: Double
    @Binding var panBase: CGSize
    @Binding var zoomOut: Double
    @Binding var panOut: CGSize

    var body: some View {
        GeometryReader { geo in
            let frameSize = CropGeometry.cropFrameSize(
                maxWidth: geo.size.width,
                maxHeight: geo.size.height,
                aspect: aspect
            )
            ZStack {
                Color.black.opacity(0.85)
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(zoom)
                    .offset(pan)
                    .frame(width: frameSize.width, height: frameSize.height)
                    .clipped()
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.white.opacity(0.9), lineWidth: 2)
                    }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { panOut = CGSize(width: panBase.width + $0.translation.width, height: panBase.height + $0.translation.height) }
                    .onEnded { _ in panBase = panOut }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { zoomOut = max(1, zoomBase * $0) }
                    .onEnded { _ in zoomBase = zoomOut }
            )
        }
    }
}