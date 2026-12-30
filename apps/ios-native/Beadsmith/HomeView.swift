import PhotosUI
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var app: AppModel
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "square.grid.3x3.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.accentColor)
                .padding(24)
                .background(Color.accentColor.opacity(0.12), in: Circle())
            Text("拼豆图案生成")
                .font(.title2.weight(.semibold))
            Text("选择一张照片，裁剪后生成可制作的拼豆图纸")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("从相册选择", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("拼豆匠")
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await MainActor.run {
                        app.pickedImageData = data
                        app.croppedImageData = nil
                        app.generateResult = nil
                        app.cropAspect = 1.0
                        app.path = [.crop]
                    }
                }
            }
        }
    }
}