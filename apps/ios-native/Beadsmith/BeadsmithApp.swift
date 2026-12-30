import SwiftUI

@main
struct BeadsmithApp: App {
    @StateObject private var appModel: AppModel
    @StateObject private var preferences: AppPreferences

    @MainActor init() {
        _appModel = StateObject(wrappedValue: AppModel(
            settingsStore: SettingsStore(),
            projectStore: ProjectStore()
        ))
        _preferences = StateObject(wrappedValue: AppPreferences())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appModel)
                .environmentObject(preferences)
                .environment(\.appPreferences, preferences)
                .environment(\.locale, preferences.effectiveLocale)
                .preferredColorScheme(preferences.preferredColorScheme)
        }
    }
}