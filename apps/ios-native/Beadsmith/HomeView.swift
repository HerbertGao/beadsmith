import PhotosUI
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var app: AppModel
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

                Text("拼豆匠")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(BeadColors.textPrimary)
                    .tracking(1.5)

                Text("把照片变成可制作的拼豆图纸")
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
                    Label("从相册选择", systemImage: "photo.on.rectangle.angled")
                }
                .buttonStyle(BeadPrimaryButtonStyle())
                .padding(.horizontal, 28)
                .padding(.bottom, 36)
            }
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
                        app.path = [.crop]
                    }
                }
            }
        }
    }

    private var workflowStrip: some View {
        HStack(spacing: 0) {
            workflowStep("选图", icon: "photo")
            workflowDivider
            workflowStep("裁剪", icon: "crop")
            workflowDivider
            workflowStep("出图纸", icon: "square.grid.3x3.fill")
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .background(BeadColors.surface, in: Capsule(style: .continuous))
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(BeadColors.border, lineWidth: 1)
        }
    }

    private func workflowStep(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(BeadColors.textPrimary)
        }
        .frame(maxWidth: .infinity)
    }

    private var workflowDivider: some View {
        Rectangle()
            .fill(BeadColors.border)
            .frame(width: 1, height: 18)
    }
}