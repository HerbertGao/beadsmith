import PhotosUI
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var prefs: AppPreferences
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [
                    Color.accentColor.opacity(0.12),
                    BeadColors.background.opacity(0.01),
                    BeadColors.background,
                ],
                center: .top,
                startRadius: 40,
                endRadius: 420
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 24)
                BrandIconBadge(size: 112)
                    .padding(.bottom, 22)

                Text(l10n(.homeTitle, prefs: prefs))
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(BeadColors.textPrimary)
                    .tracking(1.5)

                Text(l10n(.homeSubtitle, prefs: prefs))
                    .font(.subheadline)
                    .foregroundStyle(BeadColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 36)
                    .padding(.top, 10)

                workflowStrip
                    .padding(.top, 26)
                    .padding(.horizontal, 24)

                Spacer()

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label(l10n(.homePickFromAlbum, prefs: prefs), systemImage: "photo.on.rectangle.angled")
                }
                .buttonStyle(BeadPrimaryButtonStyle())
                .padding(.horizontal, 28)
                .padding(.bottom, 36)
            }
            .beadReadableContentWidth(maxWidth: 520)
        }
        .beadScreenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await MainActor.run {
                        BeadHaptics.medium()
                        app.beginNewImageFlow()
                        app.pickedImageData = data
                        app.cropAspect = 1.0
                        app.creationPath = [.crop]
                    }
                }
            }
        }
    }

    private var workflowStrip: some View {
        HStack(spacing: 8) {
            workflowStep(number: "01", title: l10n(.workflowPick, prefs: prefs))
            workflowArrow
            workflowStep(number: "02", title: l10n(.workflowCrop, prefs: prefs))
            workflowArrow
            workflowStep(number: "03", title: l10n(.workflowPattern, prefs: prefs))
        }
        .padding(.top, 4)
    }

    private var workflowArrow: some View {
        Image(systemName: "chevron.right")
            .font(.caption2.weight(.medium))
            .foregroundStyle(BeadColors.textSecondary.opacity(0.45))
    }

    private func workflowStep(number: String, title: String) -> some View {
        HStack(spacing: 5) {
            Text(number)
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(BeadColors.textSecondary.opacity(0.65))
            Text(title)
                .font(.subheadline)
                .foregroundStyle(BeadColors.textSecondary)
        }
    }
}