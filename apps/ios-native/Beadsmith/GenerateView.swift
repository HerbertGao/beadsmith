import SwiftUI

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

    private var aspect: Double { max(app.cropAspect, 0.01) }

    var body: some View {
        Form {
            if let errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            Section("尺寸（珠数）") {
                presetRow()
                HStack {
                    labeledField("宽", text: $widthText) { onWidthChanged() }
                    labeledField("高", text: $heightText) { onHeightChanged() }
                }
            }
            Section("色板") {
                Button {
                    showPaletteSheet = true
                } label: {
                    HStack {
                        Text(currentPaletteBrand)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("生成模式") {
                Picker("模式", selection: $app.settings.generator) {
                    Text("分阶段").tag(GeneratorKind.staged)
                    Text("Gerstner").tag(GeneratorKind.gerstner)
                }
                .pickerStyle(.segmented)
                .onChange(of: app.settings.generator) { _, _ in app.persistSettings() }
            }
            Section("选项") {
                Toggle("限制颜色数量", isOn: $app.settings.limitColors)
                    .tint(.accentColor)
                    .onChange(of: app.settings.limitColors) { _, _ in app.persistSettings() }
                if app.settings.limitColors {
                    TextField("最大颜色数", text: $maxColorsText)
                        .keyboardType(.numberPad)
                        .onChange(of: maxColorsText) { _, v in
                            if let n = UInt32(v) { app.settings.maxColors = n; app.persistSettings() }
                        }
                }
                Toggle("去斑", isOn: $app.settings.despeckleOn)
                    .tint(.accentColor)
                    .onChange(of: app.settings.despeckleOn) { _, _ in app.persistSettings() }
                if app.settings.despeckleOn {
                    TextField("去斑阈值", text: $despeckleText)
                        .keyboardType(.numberPad)
                        .onChange(of: despeckleText) { _, v in
                            if let n = UInt32(v) { app.settings.despeckle = n; app.persistSettings() }
                        }
                }
                Stepper(value: Binding(
                    get: { Int(app.settings.borderRings) },
                    set: { app.settings.borderRings = UInt32(max(0, min(Int(contractMaxBorderRings()), $0))); app.persistSettings() }
                ), in: 0...Int(contractMaxBorderRings())) {
                    Text("拼板边框圈数 \(app.settings.borderRings)")
                }
            }
            Section {
                Button(busy ? "生成中…" : "生成图案") { Task { await runGenerate() } }
                    .disabled(busy)
            }
        }
        .navigationTitle("参数")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaletteSheet) {
            PalettePickerSheet(selection: $app.settings.paletteId) {
                app.persistSettings()
            }
        }
        .onAppear { seedFields() }
    }

    private var currentPaletteBrand: String {
        resolvePaletteId(paletteId: app.settings.paletteId).brand
    }

    private func presetRow() -> some View {
        let presets = computePresetsForAspect(aspect: aspect)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(presets, id: \.width) { p in
                    Button("\(p.width)×\(p.height)") {
                        widthText = "\(p.width)"
                        heightText = "\(p.height)"
                        app.settings.width = p.width
                        app.persistSettings()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private func labeledField(_ title: String, text: Binding<String>, onCommit: @escaping () -> Void) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField(title, text: text)
                .keyboardType(.numberPad)
                .onChange(of: text.wrappedValue) { _, _ in onCommit() }
        }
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
            app.generateResult = GenerationResult(
                output: output,
                paletteJson: paletteJson,
                borderRings: settings.borderRings
            )
            app.path.append(.result)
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
                        Spacer()
                        if entry.id == selection {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                }
                .foregroundStyle(.primary)
            }
            .navigationTitle("选择色板")
        }
    }
}