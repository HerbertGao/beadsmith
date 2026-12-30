import SwiftUI
import UIKit

struct GenerateView: View {
    @EnvironmentObject private var app: AppModel
    @State private var widthText = ""
    @State private var heightText = ""
    @State private var maxColorsText = ""
    @State private var despeckleText = ""
    @State private var busy = false
    @State private var errorMessage: String?
    @State private var showPaletteSheet = false
    @State private var syncingSizeFields = false
    @State private var paletteSwatchHex: [String] = []

    private var aspect: Double { max(app.cropAspect, 0.01) }

    private var beadTotal: Int? {
        guard let w = UInt32(widthText), let h = UInt32(heightText) else { return nil }
        return Int(w) * Int(h)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    cropPreviewCard
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 4)
                    }
                    sizeSection
                    paletteSection
                    modeSection
                    optionsSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 100)
            }

            generateBar
        }
        .beadScreenBackground()
        .navigationTitle("参数")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaletteSheet) {
            PalettePickerSheet(selection: $app.settings.paletteId) {
                app.persistSettings()
                reloadPaletteSwatch()
            }
        }
        .onAppear {
            seedFields()
            reloadPaletteSwatch()
        }
        .onChange(of: app.settings.paletteId) { _, _ in reloadPaletteSwatch() }
    }

    private var cropPreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("已裁剪")
                .font(.caption.weight(.semibold))
                .foregroundStyle(BeadColors.textSecondary)
            HStack(spacing: 14) {
                Group {
                    if let data = app.croppedImageData, let img = UIImage(data: data) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    } else {
                        BeadColors.chipIdle
                    }
                }
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BeadColors.border, lineWidth: 1)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(sizeSummaryLine)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(BeadColors.textPrimary)
                        .monospacedDigit()
                    Text(aspectLabel)
                        .font(.caption)
                        .foregroundStyle(BeadColors.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
        .beadCard()
    }

    private var sizeSummaryLine: String {
        let dims = "\(widthText.isEmpty ? "—" : widthText) × \(heightText.isEmpty ? "—" : heightText)"
        if let total = beadTotal {
            return "\(dims) · 共 \(beadFormattedCount(total)) 颗"
        }
        return dims
    }

    private var aspectLabel: String {
        let ratio = aspect
        if abs(ratio - 1) < 0.05 { return "比例 1:1" }
        if ratio > 1 { return String(format: "比例 %.2f:1", ratio) }
        return String(format: "比例 1:%.2f", 1 / ratio)
    }

    private var sizeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("尺寸（珠数）")
            presetRow()
            HStack(spacing: 12) {
                dimensionField(title: "宽", text: $widthText) { onWidthChanged() }
                dimensionField(title: "高", text: $heightText) { onHeightChanged() }
            }
        }
        .beadCard()
    }

    private var paletteSection: some View {
        Button {
            showPaletteSheet = true
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("色板")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BeadColors.textSecondary)
                    Text(currentPaletteBrand)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(BeadColors.textPrimary)
                }
                Spacer()
                if !paletteSwatchHex.isEmpty {
                    beadPaletteSwatch(hexList: paletteSwatchHex)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BeadColors.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .beadCard()
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("生成模式")
            Picker("模式", selection: $app.settings.generator) {
                Text("分阶段").tag(GeneratorKind.staged)
                Text("Gerstner").tag(GeneratorKind.gerstner)
            }
            .pickerStyle(.segmented)
            .onChange(of: app.settings.generator) { _, _ in app.persistSettings() }
        }
        .beadCard()
    }

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("选项")
            Toggle("限制颜色数量", isOn: $app.settings.limitColors)
                .tint(Color.accentColor)
                .onChange(of: app.settings.limitColors) { _, _ in app.persistSettings() }
            if app.settings.limitColors {
                TextField("最大颜色数", text: $maxColorsText)
                    .keyboardType(.numberPad)
                    .monospacedDigit()
                    .padding(12)
                    .background(BeadColors.chipIdle, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onChange(of: maxColorsText) { _, v in
                        if let n = UInt32(v) { app.settings.maxColors = n; app.persistSettings() }
                    }
            }
            Toggle("去斑", isOn: $app.settings.despeckleOn)
                .tint(Color.accentColor)
                .onChange(of: app.settings.despeckleOn) { _, _ in app.persistSettings() }
            if app.settings.despeckleOn {
                TextField("去斑阈值", text: $despeckleText)
                    .keyboardType(.numberPad)
                    .monospacedDigit()
                    .padding(12)
                    .background(BeadColors.chipIdle, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onChange(of: despeckleText) { _, v in
                        if let n = UInt32(v) { app.settings.despeckle = n; app.persistSettings() }
                    }
            }

            Divider().overlay(BeadColors.border)

            borderRingsRow
        }
        .beadCard()
    }

    private var borderRingsRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "square.dashed")
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 4) {
                Text("拼板边框圈数")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(BeadColors.textPrimary)
                Text("新图案默认空白边框层数，0–\(contractMaxBorderRings())")
                    .font(.caption)
                    .foregroundStyle(BeadColors.textSecondary)
            }
            Spacer(minLength: 8)
            Text("\(app.settings.borderRings)")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(BeadColors.textPrimary)
                .frame(minWidth: 28, alignment: .trailing)
            Stepper(value: Binding(
                get: { Int(app.settings.borderRings) },
                set: { newVal in
                    app.settings.borderRings = UInt32(max(0, min(Int(contractMaxBorderRings()), newVal)))
                    app.persistSettings()
                    BeadHaptics.light()
                }
            ), in: 0...Int(contractMaxBorderRings())) {
                EmptyView()
            }
            .labelsHidden()
        }
        .padding(12)
        .background(BeadColors.chipIdle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BeadColors.border, lineWidth: 1)
        }
    }

    private var generateBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(BeadColors.border)
            Button {
                Task { await runGenerate() }
            } label: {
                HStack(spacing: 10) {
                    if busy {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(busy ? "生成中…" : "生成图案")
                }
            }
            .buttonStyle(BeadPrimaryButtonStyle(isEnabled: !busy))
            .disabled(busy)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(BeadColors.surface.opacity(0.98))
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(BeadColors.textSecondary)
    }

    private var currentPaletteBrand: String {
        resolvePaletteId(paletteId: app.settings.paletteId).brand
    }

    private func presetRow() -> some View {
        let presets = computePresetsForAspect(aspect: aspect)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(presets, id: \.width) { p in
                    let selected = widthText == "\(p.width)" && heightText == "\(p.height)"
                    Button("\(p.width)×\(p.height)") {
                        BeadHaptics.light()
                        widthText = "\(p.width)"
                        heightText = "\(p.height)"
                        app.settings.width = p.width
                        app.persistSettings()
                    }
                    .buttonStyle(BeadChipStyle(isSelected: selected))
                }
            }
        }
    }

    private func dimensionField(title: String, text: Binding<String>, onCommit: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(BeadColors.textSecondary)
            TextField(title, text: text)
                .keyboardType(.numberPad)
                .monospacedDigit()
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(BeadColors.chipIdle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BeadColors.border, lineWidth: 1)
                }
                .onChange(of: text.wrappedValue) { _, _ in onCommit() }
        }
        .frame(maxWidth: .infinity)
    }

    private func reloadPaletteSwatch() {
        guard let json = try? PaletteLoader.loadJson(paletteId: app.settings.paletteId),
              let colors = try? parsePaletteColors(paletteJson: json) else {
            paletteSwatchHex = []
            return
        }
        paletteSwatchHex = colors.map(\.rgbHex)
    }

    private func seedFields() {
        applyLockedPair(
            computeLockedGridPair(value: app.settings.width, aspect: aspect, valueIsWidth: true),
            persistWidth: false
        )
        maxColorsText = "\(app.settings.maxColors)"
        despeckleText = "\(app.settings.despeckle)"
    }

    private func applyLockedPair(_ pair: GridSizeDto, persistWidth: Bool) {
        syncingSizeFields = true
        widthText = "\(pair.width)"
        heightText = "\(pair.height)"
        Task { @MainActor in
            syncingSizeFields = false
        }
        if persistWidth {
            app.settings.width = pair.width
            app.persistSettings()
        }
    }

    private func onWidthChanged() {
        guard !syncingSizeFields, let w = UInt32(widthText) else { return }
        applyLockedPair(computeLockedGridPair(value: w, aspect: aspect, valueIsWidth: true), persistWidth: true)
    }

    private func onHeightChanged() {
        guard !syncingSizeFields, let h = UInt32(heightText) else { return }
        applyLockedPair(computeLockedGridPair(value: h, aspect: aspect, valueIsWidth: false), persistWidth: false)
    }

    private func runGenerate() async {
        guard let cropped = app.croppedImageData else {
            errorMessage = "请先完成裁剪"
            return
        }
        guard let width = UInt32(widthText), let height = UInt32(heightText) else {
            errorMessage = "请输入有效尺寸"
            return
        }
        if app.settings.limitColors && UInt32(maxColorsText) == nil {
            errorMessage = "已开启颜色上限，请填写有效数值"
            return
        }
        if app.settings.despeckleOn && UInt32(despeckleText) == nil {
            errorMessage = "已开启去斑，请填写有效阈值"
            return
        }
        busy = true
        errorMessage = nil
        await Task.yield()
        let flowId = app.flowGeneration
        let settings = app.settings
        let paletteId = settings.paletteId
        let maxField = UInt32(maxColorsText)
        let despeckleField = UInt32(despeckleText)
        defer { busy = false }
        do {
            let paletteJson = try PaletteLoader.loadJson(paletteId: paletteId)
            let output = try await Task.detached(priority: .userInitiated) {
                try PatternService.generate(
                    imageData: cropped,
                    paletteJson: paletteJson,
                    width: width,
                    height: height,
                    limitColors: settings.limitColors,
                    maxColorsField: maxField,
                    despeckleOn: settings.despeckleOn,
                    despeckleField: despeckleField,
                    generator: settings.generator
                )
            }.value
            guard flowId == app.flowGeneration, app.croppedImageData == cropped else { return }
            BeadHaptics.success()
            app.generateResult = GenerationResult(
                output: output,
                paletteJson: paletteJson,
                borderRings: settings.borderRings
            )
            app.creationPath.append(.result)
        } catch let err as BeadsmithError {
            errorMessage = err.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct PalettePickerSheet: View {
    @Binding var selection: String
    var onPick: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(PaletteLoader.bundledPalettes(), id: \.id) { entry in
                Button {
                    selection = entry.id
                    onPick()
                    dismiss()
                } label: {
                    HStack {
                        Text(entry.brand)
                            .foregroundStyle(BeadColors.textPrimary)
                        Spacer()
                        if entry.id == selection {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(BeadColors.background)
            .navigationTitle("选择色板")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationBackground(BeadColors.background)
    }
}