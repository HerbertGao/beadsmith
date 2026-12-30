import Photos
import SwiftUI
import UIKit

struct ResultView: View {
    @EnvironmentObject private var app: AppModel
    @State private var selectedCode: String?
    @State private var showStats = false
    @State private var saveMessage: String?

    var body: some View {
        Group {
            if let result = app.generateResult {
                resultContent(result)
            } else {
                ContentUnavailableView("暂无结果", systemImage: "square.grid.3x3")
            }
        }
        .navigationTitle("结果")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if app.generateResult != nil {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("汇总") { copySummary() }
                    Button("保存") { saveGridImage() }
                }
            }
        }
        .alert("提示", isPresented: Binding(
            get: { saveMessage != nil },
            set: { if !$0 { saveMessage = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(saveMessage ?? "")
        }
    }

    @ViewBuilder
    private func resultContent(_ result: GenerationResult) -> some View {
        let colors = (try? parsePaletteColors(paletteJson: result.paletteJson)) ?? []
        VStack(spacing: 0) {
            if let selectedCode {
                Text("色号 \(selectedCode)")
                    .font(.callout.weight(.semibold))
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(Color.accentColor.opacity(0.15))
            }
            BeadGridView(
                pattern: result.output.pattern,
                colors: colors,
                borderRings: result.borderRings,
                gridPng: result.output.gridPng,
                selectedCode: $selectedCode
            )
            HStack {
                Stepper("边框 \(result.borderRings)", value: Binding(
                    get: { Int(result.borderRings) },
                    set: { newVal in
                        guard var r = app.generateResult else { return }
                        r.borderRings = UInt32(max(0, min(Int(contractMaxBorderRings()), newVal)))
                        app.generateResult = r
                    }
                ), in: 0...Int(contractMaxBorderRings()))
                Button(showStats ? "隐藏统计" : "颜色统计") { showStats.toggle() }
            }
            .padding()
            if showStats {
                statsList(result.output.stats)
                    .frame(maxHeight: 160)
            }
        }
    }

    private func statsList(_ stats: [ColorStatDto]) -> some View {
        List(stats, id: \.code) { s in
            HStack {
                Text(s.code).fontWeight(.semibold).frame(width: 48, alignment: .leading)
                Text(s.name)
                Spacer()
                Text("\(s.count)")
            }
        }
        .listStyle(.plain)
    }

    private func copySummary() {
        guard let summary = app.generateResult?.output.summary else { return }
        UIPasteboard.general.string = summary
        saveMessage = "汇总已复制到剪贴板"
    }

    private func saveGridImage() {
        guard let png = app.generateResult?.output.gridPng else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { saveMessage = "需要相册写入权限" }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: Data(png), options: nil)
            }) { ok, err in
                DispatchQueue.main.async {
                    saveMessage = ok ? "已保存到相册" : (err?.localizedDescription ?? "保存失败")
                }
            }
        }
    }
}