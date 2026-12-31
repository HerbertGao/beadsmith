import SwiftUI
import UIKit

struct CropView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var prefs: AppPreferences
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
    @State private var localImageData: Data?
    @State private var imageBeforeBgRemoval: Data?
    @State private var bgRemovalBusy = false
    @State private var imageLoadFailed = false

    private let aspectOptions: [(String, Double)] = [
        ("1:1", 1),
        ("3:4", 3.0 / 4.0),
        ("4:3", 4.0 / 3.0),
        ("16:9", 16.0 / 9.0),
    ]

    var body: some View {
        VStack(spacing: 20) {
            if let previewImage {
                GeometryReader { geo in
                    let previewCap = min(420, max(220, geo.size.height * 0.52))
                    VStack(spacing: 20) {
                        CropPreview(
                            image: previewImage,
                            aspect: aspect,
                            zoom: zoom,
                            pan: pan,
                            zoomBase: $zoomBase,
                            panBase: $panBase,
                            zoomOut: $zoom,
                            panOut: $pan
                        )
                        .frame(maxWidth: .infinity)
                        .aspectRatio(CGFloat(aspect), contentMode: .fit)
                        .frame(maxHeight: previewCap)
                        .padding(.horizontal, 16)

                        aspectPicker
                            .padding(.horizontal, 16)

                        HStack(spacing: 10) {
                            BeadToolButton(title: l10n(.cropRotateLeft, prefs: prefs), systemImage: "rotate.left") {
                                quarterTurns = (quarterTurns + 3) % 4
                            }
                            BeadToolButton(title: l10n(.cropMirror, prefs: prefs), systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") {
                                flipH.toggle()
                            }
                            BeadToolButton(title: l10n(.cropReset, prefs: prefs), systemImage: "arrow.counterclockwise") {
                                resetFraming()
                            }
                        }
                        .padding(.horizontal, 16)
                        .beadReadableContentWidth(maxWidth: 600)

                        HStack(spacing: 10) {
                            BeadToolButton(
                                title: l10n(.cropRemoveBackground, prefs: prefs),
                                systemImage: "person.crop.rectangle"
                            ) {
                                removeBackground()
                            }
                            .disabled(bgRemovalBusy || previewImage == nil)
                            if imageBeforeBgRemoval != nil {
                                BeadToolButton(
                                    title: l10n(.cropRestoreOriginal, prefs: prefs),
                                    systemImage: "arrow.uturn.backward"
                                ) {
                                    restoreOriginalAfterBgRemoval()
                                }
                                .disabled(bgRemovalBusy)
                            }
                        }
                        .padding(.horizontal, 16)
                        .beadReadableContentWidth(maxWidth: 600)

                        if bgRemovalBusy {
                            ProgressView(l10n(.cropRemovingBackground, prefs: prefs))
                                .font(.footnote)
                                .tint(Color.accentColor)
                        }

                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .layoutPriority(1)
            } else if imageLoadFailed {
                ContentUnavailableView(
                    l10n(.cropCannotReadTitle, prefs: prefs),
                    systemImage: "exclamationmark.triangle",
                    description: Text(l10n(.cropCannotReadDescription, prefs: prefs))
                )
            } else if app.pickedImageData != nil {
                ProgressView(l10n(.cropLoading, prefs: prefs))
                    .tint(Color.accentColor)
            } else {
                ContentUnavailableView(l10n(.cropNoImage, prefs: prefs), systemImage: "photo")
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal)
            }
        }
        .beadScreenBackground()
        .navigationTitle(l10n(.cropTitle, prefs: prefs))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: confirmCrop) {
                    Label(l10n(.cropConfirm, prefs: prefs), systemImage: "checkmark")
                }
                .fontWeight(.semibold)
            }
        }
        .onAppear { syncImageSession() }
        .onChange(of: app.pickedImageData) { _, _ in syncImageSession() }
        .onChange(of: quarterTurns) { _, _ in refreshPreviewImage() }
        .onChange(of: flipH) { _, _ in refreshPreviewImage() }
    }

    private var aspectPicker: some View {
        HStack(spacing: 8) {
            ForEach(aspectOptions, id: \.1) { label, value in
                Button(label) {
                    BeadHaptics.light()
                    aspect = value
                }
                .buttonStyle(BeadChipStyle(isSelected: abs(aspect - value) < 0.001))
            }
        }
    }

    private func syncImageSession() {
        guard let data = app.pickedImageData else {
            previewImage = nil
            trackedImageData = nil
            imageLoadFailed = false
            return
        }
        if trackedImageData != data {
            trackedImageData = data
            localImageData = data
            imageBeforeBgRemoval = nil
            isBackgroundRemoved = false
            aspect = 1.0
            imageLoadFailed = false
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

    private func removeBackground() {
        guard let source = previewImage, !bgRemovalBusy else { return }
        errorMessage = nil
        bgRemovalBusy = true
        Task {
            defer { Task { @MainActor in bgRemovalBusy = false } }
            do {
                let cutout = try await Task.detached(priority: .userInitiated) {
                    try ForegroundSegmentation.removeBackground(from: source)
                }.value
                await MainActor.run {
                    if imageBeforeBgRemoval == nil {
                        imageBeforeBgRemoval = source.pngData()
                    }
                    guard let png = cutout.pngData() else {
                        errorMessage = l10n(.cropErrorEncode, prefs: prefs)
                        return
                    }
                    localImageData = png
                    quarterTurns = 0
                    flipH = false
                    isBackgroundRemoved = true
                    refreshPreviewImage()
                    BeadHaptics.success()
                }
            } catch ForegroundSegmentation.Error.noSubject {
                await MainActor.run {
                    errorMessage = l10n(.cropNoSubjectFound, prefs: prefs)
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func restoreOriginalAfterBgRemoval() {
        guard let data = imageBeforeBgRemoval else { return }
        errorMessage = nil
        localImageData = data
        imageBeforeBgRemoval = nil
        isBackgroundRemoved = false
        quarterTurns = 0
        flipH = false
        refreshPreviewImage()
        BeadHaptics.light()
    }

    private func refreshPreviewImage() {
        guard let data = localImageData ?? app.pickedImageData, let raw = UIImage(data: data) else {
            previewImage = nil
            imageLoadFailed = app.pickedImageData != nil
            return
        }
        imageLoadFailed = false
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
            errorMessage = l10n(.cropErrorRead, prefs: prefs)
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
            errorMessage = l10n(.cropErrorCrop, prefs: prefs)
            return
        }
        let out = UIImage(cgImage: cropped)
        guard let png = out.pngData() else {
            errorMessage = l10n(.cropErrorEncode, prefs: prefs)
            return
        }
        BeadHaptics.success()
        app.croppedImageData = png
        app.cropAspect = aspect
        app.creationPath.append(.generate)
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
            let frameSize = geo.size
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(BeadColors.cropWorkbench)
                BeadTransparencyCheckerboard(cell: 12)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(zoom)
                    .offset(pan)
                    .frame(width: frameSize.width, height: frameSize.height)
                    .clipped()
                    .overlay { CropCompositionOverlay() }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(BeadColors.border.opacity(0.5), lineWidth: 1)
            }
            .frame(width: frameSize.width, height: frameSize.height)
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

private struct CropCompositionOverlay: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let corner: CGFloat = min(w, h) * 0.08
            ZStack {
                Path { p in
                    for i in 1..<3 {
                        let x = w * CGFloat(i) / 3
                        let y = h * CGFloat(i) / 3
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: h))
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: w, y: y))
                    }
                }
                .stroke(Color.white.opacity(0.35), lineWidth: 0.75)

                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color.white.opacity(0.92), lineWidth: 2)

                cornerMarkers(size: CGSize(width: w, height: h), len: corner)
            }
        }
        .allowsHitTesting(false)
    }

    private func cornerMarkers(size: CGSize, len: CGFloat) -> some View {
        Canvas { context, _ in
            var stroke = StrokeStyle(lineWidth: 3, lineCap: .round)
            let color = Color.white
            let inset: CGFloat = 2
            let w = size.width
            let h = size.height
            let corners: [(CGPoint, CGPoint, CGPoint)] = [
                (CGPoint(x: inset, y: inset + len), CGPoint(x: inset, y: inset), CGPoint(x: inset + len, y: inset)),
                (CGPoint(x: w - inset - len, y: inset), CGPoint(x: w - inset, y: inset), CGPoint(x: w - inset, y: inset + len)),
                (CGPoint(x: w - inset, y: h - inset - len), CGPoint(x: w - inset, y: h - inset), CGPoint(x: w - inset - len, y: h - inset)),
                (CGPoint(x: inset + len, y: h - inset), CGPoint(x: inset, y: h - inset), CGPoint(x: inset, y: h - inset - len)),
            ]
            for (a, b, c) in corners {
                var path = Path()
                path.move(to: a)
                path.addLine(to: b)
                path.addLine(to: c)
                context.stroke(path, with: .color(color), style: stroke)
            }
        }
    }
}