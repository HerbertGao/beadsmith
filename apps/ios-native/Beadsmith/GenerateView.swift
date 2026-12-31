import SwiftUI
import UIKit

struct GenerateView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var prefs: AppPreferences
    @State private var gridWidth: UInt32 = 50
    @State private var gridHeight: UInt32 = 50
    @State private var busy = false
    @State private var errorMessage: String?
    @State private var showPaletteSheet = false
    @State private var syncingSizeFields = false
    @State private var paletteSwatchHex: [String] = []

    private var aspect: Double { max(app.cropAspect, 0.01) }

    private var gridMin: Int { Int(contractGridMin()) }
    private var gridMax: Int { Int(contractGridMax()) }

    private var beadTotal: Int? {
        Int(gridWidth) * Int(gridHeight)
    }

    var body: some View {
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
            .padding(.bottom, 16)
            .beadReadableContentWidth(maxWidth: 600)
        }
        .scrollDismissesKeyboard(.interactively)
        .beadScreenBackground()
        .navigationTitle(l10n(.generateTitle, prefs: prefs))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            generateBar
                .beadReadableContentWidth(maxWidth: 600)
        }
        .sheet(isPresented: $showPaletteSheet) {
            PalettePickerSheet(selection: $app.settings.paletteId) {
                app.persistSettings()
                reloadPaletteSwatch()
            }
            .environmentObject(prefs)
        }
        .onAppear {
            seedFields()
            reloadPaletteSwatch()
        }
        .onChange(of: app.settings.paletteId) { _, _ in reloadPaletteSwatch() }
    }

    private var cropPreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(l10n(.croppedLabel, prefs: prefs))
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
        L10n.sizeDimensionsLine(
            widthText: "\(gridWidth)",
            heightText: "\(gridHeight)",
            totalBeads: beadTotal,
            languageMode: prefs.languageMode
        )
    }

    private var aspectLabel: String {
        L10n.aspectRatioLabel(aspect, languageMode: prefs.languageMode)
    }

    private var sizeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(l10n(.sizeSectionTitle, prefs: prefs))
            presetRow()
            VStack(spacing: 10) {
                gridDimensionStepper(title: l10n(.widthBeads, prefs: prefs), valueIsWidth: true)
                gridDimensionStepper(title: l10n(.heightBeads, prefs: prefs), valueIsWidth: false)
            }
        }
        .beadCard()
    }

    private func gridDimensionStepper(title: String, valueIsWidth: Bool) -> some View {
        BeadNumericStepperRow(
            title: title,
            value: Binding(
                get: { valueIsWidth ? Int(gridWidth) : Int(gridHeight) },
                set: { newVal in
                    guard !syncingSizeFields else { return }
                    let pair = computeLockedGridPair(
                        value: UInt32(newVal),
                        aspect: aspect,
                        valueIsWidth: valueIsWidth
                    )
                    applyLockedPair(pair, persistWidth: valueIsWidth)
                    BeadHaptics.light()
                }
            ),
            range: gridMin...gridMax
        )
    }

    private var paletteSection: some View {
        Button {
            showPaletteSheet = true
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n(.paletteLabel, prefs: prefs))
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
            sectionTitle(l10n(.modeSectionTitle, prefs: prefs))
            Picker(l10n(.modePickerAccessibility, prefs: prefs), selection: $app.settings.generator) {
                Text(l10n(.modeStaged, prefs: prefs)).tag(GeneratorKind.staged)
                Text("Gerstner").tag(GeneratorKind.gerstner)
            }
            .pickerStyle(.segmented)
            .onChange(of: app.settings.generator) { _, _ in app.persistSettings() }

            Text(L10n.generatorModeCaption(app.settings.generator, languageMode: prefs.languageMode))
                .font(.caption)
                .foregroundStyle(BeadColors.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .beadCard()
    }

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(l10n(.optionsSectionTitle, prefs: prefs))
            Toggle(l10n(.limitColors, prefs: prefs), isOn: $app.settings.limitColors)
                .tint(Color.accentColor)
                .onChange(of: app.settings.limitColors) { _, _ in app.persistSettings() }
            if app.settings.limitColors {
                BeadNumericStepperRow(
                    title: l10n(.maxColors, prefs: prefs),
                    value: Binding(
                        get: {
                            min(Self.maxColorsStepperUpper, max(1, Int(app.settings.maxColors)))
                        },
                        set: { newVal in
                            app.settings.maxColors = UInt32(
                                min(Self.maxColorsStepperUpper, max(1, newVal))
                            )
                            app.persistSettings()
                            BeadHaptics.light()
                        }
                    ),
                    range: 1...Self.maxColorsStepperUpper
                )
            }

            Toggle(l10n(.despeckle, prefs: prefs), isOn: $app.settings.despeckleOn)
                .tint(Color.accentColor)
                .onChange(of: app.settings.despeckleOn) { _, _ in app.persistSettings() }

            Text(l10n(.despeckleCaption, prefs: prefs))
                .font(.caption)
                .foregroundStyle(BeadColors.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if app.settings.despeckleOn {
                BeadNumericStepperRow(
                    title: l10n(.despeckleThreshold, prefs: prefs),
                    value: Binding(
                        get: { Int(app.settings.despeckle) },
                        set: { newVal in
                            app.settings.despeckle = UInt32(
                                min(Self.despeckleStepperUpper, max(0, newVal))
                            )
                            app.persistSettings()
                            BeadHaptics.light()
                        }
                    ),
                    range: 0...Self.despeckleStepperUpper
                )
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
                Text(l10n(.borderRingsTitle, prefs: prefs))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(BeadColors.textPrimary)
                Text(L10n.borderRingsHelper(max: Int(contractMaxBorderRings()), languageMode: prefs.languageMode))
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
                    Text(busy ? l10n(.generating, prefs: prefs) : l10n(.generatePattern, prefs: prefs))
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
                    let selected = gridWidth == p.width && gridHeight == p.height
                    Button("\(p.width)×\(p.height)") {
                        BeadHaptics.light()
                        applyLockedPair(
                            GridSizeDto(width: p.width, height: p.height),
                            persistWidth: true
                        )
                    }
                    .buttonStyle(BeadChipStyle(isSelected: selected))
                }
            }
        }
    }

    private func reloadPaletteSwatch() {
        guard let json = try? PaletteLoader.loadJson(paletteId: app.settings.paletteId, languageMode: prefs.languageMode),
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
        var normalized = false
        if app.settings.maxColors < 1 {
            app.settings.maxColors = 1
            normalized = true
        } else if app.settings.maxColors > Self.maxColorsStepperUpper {
            app.settings.maxColors = UInt32(Self.maxColorsStepperUpper)
            normalized = true
        }
        if app.settings.despeckle > Self.despeckleStepperUpper {
            app.settings.despeckle = UInt32(Self.despeckleStepperUpper)
            normalized = true
        }
        if normalized {
            app.persistSettings()
        }
    }

    private func applyLockedPair(_ pair: GridSizeDto, persistWidth: Bool) {
        syncingSizeFields = true
        gridWidth = pair.width
        gridHeight = pair.height
        Task { @MainActor in
            syncingSizeFields = false
        }
        if persistWidth {
            app.settings.width = pair.width
            app.persistSettings()
        }
    }

    private func runGenerate() async {
        guard let cropped = app.croppedImageData else {
            errorMessage = l10n(.errorNoCrop, prefs: prefs)
            return
        }
        let width = gridWidth
        let height = gridHeight
        guard width >= contractGridMin(), width <= contractGridMax(),
              height >= contractGridMin(), height <= contractGridMax() else {
            errorMessage = l10n(.errorInvalidSize, prefs: prefs)
            return
        }
        busy = true
        errorMessage = nil
        await Task.yield()
        let flowId = app.flowGeneration
        let settings = app.settings
        let paletteId = settings.paletteId
        let maxField: UInt32? = settings.limitColors ? settings.maxColors : nil
        let despeckleField: UInt32? = settings.despeckleOn ? settings.despeckle : nil
        defer { busy = false }
        do {
            let paletteJson = try PaletteLoader.loadJson(paletteId: paletteId, languageMode: prefs.languageMode)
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

    /// UI stepper ceiling for max colors (engine accepts larger u32 when passed from other clients).
    private static let maxColorsStepperUpper = 512
    /// Practical despeckle threshold range in the stepper (`0` = engine no-op).
    private static let despeckleStepperUpper = 64
}

private struct PalettePickerSheet: View {
    @Binding var selection: String
    var onPick: () -> Void
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var prefs: AppPreferences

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
            .navigationTitle(l10n(.selectPaletteTitle, prefs: prefs))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationBackground(BeadColors.background)
    }
}