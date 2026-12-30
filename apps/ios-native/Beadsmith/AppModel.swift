import Foundation
import SwiftUI
import PhotosUI

enum AppTab: Hashable {
    case create
    case favorites
    case profile
}

enum AppRoute: Hashable {
    case crop
    case generate
    case result
}

@MainActor
final class AppModel: ObservableObject {
    @Published var selectedTab: AppTab = .create
    @Published var creationPath: [AppRoute] = []
    @Published var favoritesPath: [FavoriteRoute] = []
    @Published var pickedImageData: Data?
    @Published var croppedImageData: Data?
    @Published var cropAspect: Double = 1.0
    @Published var generateResult: GenerationResult?
    @Published var settings: GenerateSettingsState
    /// Bumped when the user starts a new image or invalidates in-flight generation.
    private(set) var flowGeneration: UInt64 = 0

    let settingsStore: SettingsStore
    let projectStore: ProjectStore

    init(settingsStore: SettingsStore = SettingsStore(), projectStore: ProjectStore = ProjectStore()) {
        self.settingsStore = settingsStore
        self.projectStore = projectStore
        self.settings = settingsStore.load()
        projectStore.reload()
    }

    func resetFlow() {
        creationPath = []
        pickedImageData = nil
        croppedImageData = nil
        generateResult = nil
        flowGeneration &+= 1
    }

    func beginNewImageFlow() {
        flowGeneration &+= 1
        croppedImageData = nil
        generateResult = nil
    }

    func persistSettings() {
        settingsStore.save(settings)
    }
}

struct GenerationResult: Hashable {
    let output: GenerateOutputDto
    let paletteJson: String
    var borderRings: UInt32
}