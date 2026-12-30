import SwiftUI

struct RootView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        NavigationStack(path: $app.path) {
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
                }
        }
        .tint(Color.accentColor)
    }
}