import Photos
import SwiftUI

enum FavoriteRoute: Hashable {
    case detail(String)
}

struct FavoritesView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var prefs: AppPreferences
    @State private var renameTarget: ProjectSummary?
    @State private var renameText = ""
    @State private var deleteTarget: ProjectSummary?
    @State private var toastMessage: String?

    private var gridColumns: [GridItem] {
        if horizontalSizeClass == .regular {
            return [GridItem(.adaptive(minimum: 152, maximum: 220), spacing: 12)]
        }
        return [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12),
        ]
    }

    var body: some View {
        Group {
            if app.projectStore.projects.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(app.projectStore.projects) { project in
                            NavigationLink(value: FavoriteRoute.detail(project.id)) {
                                projectCard(project)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    renameTarget = project
                                    renameText = project.name
                                } label: {
                                    Label(l10n(.rename, prefs: prefs), systemImage: "pencil")
                                }
                                Button {
                                    exportProject(project)
                                } label: {
                                    Label(l10n(.exportToAlbum, prefs: prefs), systemImage: "square.and.arrow.down")
                                }
                                Button(role: .destructive) {
                                    deleteTarget = project
                                } label: {
                                    Label(l10n(.delete, prefs: prefs), systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(16)
                    .beadReadableContentWidth(maxWidth: 720)
                }
            }
        }
        .beadScreenBackground()
        .navigationTitle(l10n(.tabFavorites, prefs: prefs))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: FavoriteRoute.self) { route in
            switch route {
            case .detail(let id):
                ResultView(favoriteProjectId: id)
                    .toolbar(.hidden, for: .tabBar)
                    .toolbar(.visible, for: .navigationBar)
            }
        }
        .onAppear {
            app.projectStore.reload()
        }
        .alert(l10n(.rename, prefs: prefs), isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField(l10n(.newName, prefs: prefs), text: $renameText)
            Button(l10n(.cancel, prefs: prefs), role: .cancel) { renameTarget = nil }
            Button(l10n(.rename, prefs: prefs)) {
                if let target = renameTarget {
                    try? app.projectStore.rename(id: target.id, name: renameText)
                }
                renameTarget = nil
            }
        }
        .alert(l10n(.deleteProjectTitle, prefs: prefs), isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        )) {
            Button(l10n(.cancel, prefs: prefs), role: .cancel) { deleteTarget = nil }
            Button(l10n(.delete, prefs: prefs), role: .destructive) {
                if let target = deleteTarget {
                    try? app.projectStore.delete(id: target.id)
                    app.favoritesPath.removeAll { route in
                        if case .detail(let id) = route { return id == target.id }
                        return false
                    }
                }
                deleteTarget = nil
            }
        } message: {
            Text(l10n(.deleteProjectMessage, prefs: prefs))
        }
        .alert(l10n(.alertNotice, prefs: prefs), isPresented: Binding(
            get: { toastMessage != nil },
            set: { if !$0 { toastMessage = nil } }
        )) {
            Button(l10n(.alertOK, prefs: prefs), role: .cancel) {}
        } message: {
            Text(toastMessage ?? "")
        }
    }

    private var emptyState: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 12) {
                    ContentUnavailableView {
                        Label(l10n(.favoritesEmptyTitle, prefs: prefs), systemImage: "heart")
                    } description: {
                        Text(l10n(.favoritesEmptySubtitle, prefs: prefs))
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    Button(l10n(.goCreate, prefs: prefs)) {
                        app.selectedTab = .create
                    }
                    .buttonStyle(BeadPrimaryButtonStyle())
                    .padding(.horizontal, 28)
                }
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .center)
            }
        }
    }

    private func projectCard(_ project: ProjectSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(BeadColors.surfaceElevated)
                if let uiImage = UIImage(contentsOfFile: project.previewFileURL.path) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "square.grid.3x3")
                        .font(.largeTitle)
                        .foregroundStyle(BeadColors.textSecondary)
                }
            }
            .frame(height: 148)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(BeadColors.border, lineWidth: 1)
            }

            Text(project.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BeadColors.textPrimary)
                .lineLimit(2)

            Text("\(project.width)×\(project.height)")
                .font(.caption)
                .foregroundStyle(BeadColors.textSecondary)
                .monospacedDigit()
        }
        .padding(10)
        .background(BeadColors.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(BeadColors.border, lineWidth: 1)
        }
    }

    private func exportProject(_ project: ProjectSummary) {
        guard let png = try? app.projectStore.gridPngData(id: project.id) else {
            toastMessage = l10n(.exportFailed, prefs: prefs)
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    toastMessage = l10n(.photoPermissionRequired, prefs: prefs)
                }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: png, options: nil)
            }) { ok, err in
                DispatchQueue.main.async {
                    if ok { BeadHaptics.success() }
                    if ok {
                        toastMessage = l10n(.savedToAlbum, prefs: prefs)
                    } else {
                        toastMessage = err?.localizedDescription ?? l10n(.saveFailed, prefs: prefs)
                    }
                }
            }
        }
    }
}