import Photos
import SwiftUI
import UIKit

struct ResultView: View {
    @EnvironmentObject private var app: AppModel
    @State private var selectedCode: String?
    @State private var showStatsSheet = false
    @State private var saveMessage: String?

    var body: some View {
        Group {
            if let result = app.generateResult {
                resultContent(result)
            } else {
                ContentUnavailableView("暂无结果", systemImage: "square.grid.3x3")
            }
        }
        .beadScreenBackground()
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
        .sheet(isPresented: $showStatsSheet) {
            if let result = app.generateResult {
                statsSheet(result)
            }
        }
    }

    @ViewBuilder
    private func resultContent(_ result: GenerationResult) -> some View {
        let colors = (try? parsePaletteColors(paletteJson: result.paletteJson)) ?? []
        let stats = result.output.stats
        VStack(spacing: 0) {
            if let selectedCode, let meta = colorMeta(for: selectedCode, colors: colors, stats: stats) {
                selectedColorCard(meta)
            }
            BeadGridView(
                pattern: result.output.pattern,
                colors: colors,
                borderRings: result.borderRings,
                selectedCode: $selectedCode
            )
            resultFooter(result, stats: stats)
        }
    }

    private func selectedColorCard(_ meta: ColorMeta) -> some View {
        HStack(spacing: 14) {
            BeadColorDot(hex: meta.hex, diameter: 36, showsRing: true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(meta.code)
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                    Text(meta.name)
                        .font(.subheadline)
                        .foregroundStyle(BeadColors.textSecondary)
                        .lineLimit(1)
                }
                Text("共 \(beadFormattedCount(meta.count)) 颗")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(BeadColors.textSecondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(BeadColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(BeadColors.border, lineWidth: 1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func resultFooter(_ result: GenerationResult, stats: [ColorStatDto]) -> some View {
        let pattern = result.output.pattern
        let totalBeads = Int(pattern.width) * Int(pattern.height)
        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                Label {
                    Stepper(value: Binding(
                        get: { Int(result.borderRings) },
                        set: { newVal in
                            guard var r = app.generateResult else { return }
                            r.borderRings = UInt32(max(0, min(Int(contractMaxBorderRings()), newVal)))
                            app.generateResult = r
                            BeadHaptics.light()
                        }
                    ), in: 0...Int(contractMaxBorderRings())) {
                        Text("边框")
                            .font(.subheadline.weight(.medium))
                    }
                } icon: {
                    Image(systemName: "square.dashed")
                        .foregroundStyle(Color.accentColor)
                }
                .monospacedDigit()

                Spacer()

                Button {
                    showStatsSheet = true
                } label: {
                    Label("颜色统计", systemImage: "list.bullet")
                        .font(.subheadline.weight(.medium))
                }
            }

            HStack {
                Text("共 \(beadFormattedCount(totalBeads)) 颗")
                    .monospacedDigit()
                Text("·")
                Text("\(stats.count) 种颜色")
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(BeadColors.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(BeadColors.surface)
        .overlay(alignment: .top) { Divider().overlay(BeadColors.border) }
    }

    private func statsSheet(_ result: GenerationResult) -> some View {
        let colors = (try? parsePaletteColors(paletteJson: result.paletteJson)) ?? []
        return NavigationStack {
            List(result.output.stats, id: \.code) { stat in
                Button {
                    selectedCode = stat.code
                    showStatsSheet = false
                    BeadHaptics.light()
                } label: {
                    HStack(spacing: 12) {
                        if let hex = colors.first(where: { $0.code == stat.code })?.rgbHex {
                            BeadColorDot(hex: hex, diameter: 22)
                        }
                        Text(stat.code)
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                            .frame(width: 52, alignment: .leading)
                        Text(stat.name)
                            .foregroundStyle(BeadColors.textSecondary)
                            .lineLimit(1)
                        Spacer()
                        Text(beadFormattedCount(Int(stat.count)))
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(BeadColors.background)
            .navigationTitle("颜色统计")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showStatsSheet = false }
                }
            }
        }
        .presentationBackground(BeadColors.background)
    }

    private struct ColorMeta {
        let code: String
        let name: String
        let hex: String
        let count: Int
    }

    private func colorMeta(for code: String, colors: [PaletteColorDto], stats: [ColorStatDto]) -> ColorMeta? {
        let stat = stats.first { $0.code == code }
        let palette = colors.first { $0.code == code }
        guard let stat else { return nil }
        return ColorMeta(
            code: code,
            name: stat.name,
            hex: palette?.rgbHex ?? "888888",
            count: Int(stat.count)
        )
    }

    private func copySummary() {
        guard let summary = app.generateResult?.output.summary else { return }
        UIPasteboard.general.string = summary
        BeadHaptics.success()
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
                req.addResource(with: .photo, data: png, options: nil)
            }) { ok, err in
                DispatchQueue.main.async {
                    if ok {
                        BeadHaptics.success()
                    }
                    saveMessage = ok ? "已保存到相册" : (err?.localizedDescription ?? "保存失败")
                }
            }
        }
    }
}