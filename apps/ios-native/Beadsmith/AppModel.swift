import Foundation
import SwiftUI
import PhotosUI

enum AppRoute: Hashable {
    case crop
    case generate
    case result
}

@MainActor
final class AppModel: ObservableObject {
    @Published var path: [AppRoute] = []
    @Published var pickedImageData: Data?
    @Published var croppedImageData: Data?
    @Published var cropAspect: Double = 1.0
    @Published var generateResult: GenerationResult?
    @Published var settings: GenerateSettingsState
    /// Bumped when the user starts a new image or invalidates in-flight generation.
    private(set) var flowGeneration: UInt64 = 0

    let settingsStore: SettingsStore

    init(settingsStore: SettingsStore = SettingsStore()) {
        self.settingsStore = settingsStore
        self.settings = settingsStore.load()
    }

    func resetFlow() {
        path = []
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