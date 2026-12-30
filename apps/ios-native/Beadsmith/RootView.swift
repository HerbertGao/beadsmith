import SwiftUI

struct RootView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var prefs: AppPreferences

    var body: some View {
        TabView(selection: $app.selectedTab) {
            creationTab
                .tabItem {
                    Label(l10n(.tabCreate, prefs: prefs), systemImage: "paintbrush.pointed")
                }
                .tag(AppTab.create)

            favoritesTab
                .tabItem {
                    Label(l10n(.tabFavorites, prefs: prefs), systemImage: "heart")
                }
                .tag(AppTab.favorites)

            profileTab
                .tabItem {
                    Label(l10n(.tabProfile, prefs: prefs), systemImage: "person.crop.circle")
                }
                .tag(AppTab.profile)
        }
        .tint(Color.accentColor)
    }

    private var creationTab: some View {
        NavigationStack(path: $app.creationPath) {
            HomeView()
                .navigationDestination(for: AppRoute.self) { route in
                    Group {
                        switch route {
                        case .crop:
                            CropView()
                        case .generate:
                            GenerateView()
                        case .result:
                            ResultView()
                        }
                    }
                    .toolbar(.visible, for: .navigationBar)
                    .toolbar(.hidden, for: .tabBar)
                }
        }
        .toolbar(app.creationPath.isEmpty ? .visible : .hidden, for: .tabBar)
    }

    private var favoritesTab: some View {
        NavigationStack(path: $app.favoritesPath) {
            FavoritesView()
        }
        .toolbar(app.favoritesPath.isEmpty ? .visible : .hidden, for: .tabBar)
    }

    private var profileTab: some View {
        NavigationStack {
            ProfileView()
        }
    }
}