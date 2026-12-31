import Photos
import SwiftUI
import UIKit

struct ResultView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var prefs: AppPreferences

    /// When set, loads a saved project without touching `app.generateResult`.
    var favoriteProjectId: String? = nil

    @State private var favoriteResult: GenerationResult?
    @State private var loadError: String?
    @State private var selectedCode: String?
    @State private var showStatsSheet = false
    @State private var saveMessage: String?

    private var isFavoriteMode: Bool { favoriteProjectId != nil }

    private var activeResult: GenerationResult? {
        if isFavoriteMode {
            return favoriteResult
        }
        return app.generateResult
    }

    var body: some View {
        Group {
            if let loadError {
                ContentUnavailableView(
                    l10n(.cannotOpen, prefs: prefs),
                    systemImage: "exclamationmark.triangle",
                    description: Text(loadError)
                )
            } else if let result = activeResult {
                resultContent(result, mutable: !isFavoriteMode)
            } else if isFavoriteMode {
                ProgressView()
            } else {
                ContentUnavailableView(l10n(.noResult, prefs: prefs), systemImage: "square.grid.3x3")
            }
        }
        .beadScreenBackground()
        .navigationTitle(l10n(.resultTitle, prefs: prefs))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: favoriteProjectId) {
            guard let id = favoriteProjectId else { return }
            favoriteResult = nil
            loadError = nil
            do {
                favoriteResult = try app.projectStore.loadGenerationResult(id: id, languageMode: prefs.languageMode)
            } catch {
                loadError = error.localizedDescription
            }
        }
        .toolbar {
            if activeResult != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            copySummary()
                        } label: {
                            Label(l10n(.copySummary, prefs: prefs), systemImage: "doc.on.doc")
                        }
                        if !isFavoriteMode {
                            Button {
                                addToFavorites()
                            } label: {
                                Label(l10n(.favorite, prefs: prefs), systemImage: "heart")
                            }
                        }
                        Button {
                            saveGridImage()
                        } label: {
                            Label(l10n(.saveToAlbum, prefs: prefs), systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Label(l10n(.moreActions, prefs: prefs), systemImage: "ellipsis.circle")
                            .symbolRenderingMode(.hierarchical)
                    }
                }
            }
        }
        .alert(l10n(.alertNotice, prefs: prefs), isPresented: Binding(
            get: { saveMessage != nil },
            set: { if !$0 { saveMessage = nil } }
        )) {
            Button(l10n(.alertOK, prefs: prefs), role: .cancel) {}
        } message: {
            Text(saveMessage ?? "")
        }
        .sheet(isPresented: $showStatsSheet) {
            if let result = activeResult {
                statsSheet(result)
            }
        }
    }

    @ViewBuilder
    private func resultContent(_ result: GenerationResult, mutable: Bool) -> some View {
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
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .layoutPriority(1)
            resultFooter(result, stats: stats, mutable: mutable)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func selectedColorCard(_ meta: ColorMeta) -> some View {
        HStack(spacing: 14) {
            BeadColorDot(hex: meta.hex, diameter: 36, showsRing: true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(meta.code)
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                    if showsDistinctColorName(code: meta.code, name: meta.name) {
                        Text(meta.name)
                            .font(.subheadline)
                            .foregroundStyle(BeadColors.textSecondary)
                            .lineLimit(1)
                    }
                }
                Text(L10n.beadCount(meta.count, languageMode: prefs.languageMode, prefixTotal: true))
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

    private func resultFooter(_ result: GenerationResult, stats: [ColorStatDto], mutable: Bool) -> some View {
        let pattern = result.output.pattern
        let totalBeads = Int(pattern.width) * Int(pattern.height)
        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                if mutable {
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
                            Text(l10n(.borderLabel, prefs: prefs))
                                .font(.subheadline.weight(.medium))
                        }
                    } icon: {
                        Image(systemName: "square.dashed")
                            .foregroundStyle(Color.accentColor)
                    }
                    .monospacedDigit()
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "square.dashed")
                            .foregroundStyle(Color.accentColor)
                        Text(l10n(.borderLabel, prefs: prefs))
                            .font(.subheadline.weight(.medium))
                        Text("\(result.borderRings)")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                    }
                }

                Spacer()

                Button {
                    showStatsSheet = true
                } label: {
                    Label(l10n(.colorStats, prefs: prefs), systemImage: "list.bullet")
                        .font(.subheadline.weight(.medium))
                }
            }

            HStack {
                Text(L10n.beadCount(totalBeads, languageMode: prefs.languageMode, prefixTotal: true))
                    .monospacedDigit()
                Text("·")
                Text(L10n.colorTypeCount(stats.count, languageMode: prefs.languageMode))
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
                        if showsDistinctColorName(code: stat.code, name: stat.name) {
                            Text(stat.name)
                                .foregroundStyle(BeadColors.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(beadFormattedCount(Int(stat.count), languageMode: prefs.languageMode))
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(BeadColors.background)
            .navigationTitle(l10n(.colorStats, prefs: prefs))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        showStatsSheet = false
                    } label: {
                        Label(l10n(.done, prefs: prefs), systemImage: "checkmark")
                    }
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

    private func showsDistinctColorName(code: String, name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return trimmed.compare(code, options: .caseInsensitive) != .orderedSame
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
        guard let summary = activeResult?.output.summary else { return }
        UIPasteboard.general.string = summary
        BeadHaptics.success()
        saveMessage = l10n(.summaryCopied, prefs: prefs)
    }

    private func addToFavorites() {
        guard let result = app.generateResult else { return }
        let paletteId = app.settings.paletteId
        let paletteName = resolvePaletteId(paletteId: paletteId).brand
        do {
            _ = try app.projectStore.saveFavorite(
                from: result,
                paletteId: paletteId,
                paletteName: paletteName,
                languageMode: prefs.languageMode,
                name: nil
            )
            BeadHaptics.success()
            saveMessage = l10n(.favoritedToast, prefs: prefs)
        } catch {
            saveMessage = error.localizedDescription
        }
    }

    private func saveGridImage() {
        guard let png = activeResult?.output.gridPng else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { saveMessage = l10n(.photoPermissionRequired, prefs: prefs) }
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
                    saveMessage = ok
                        ? l10n(.savedToAlbum, prefs: prefs)
                        : (err?.localizedDescription ?? l10n(.saveFailed, prefs: prefs))
                }
            }
        }
    }
}