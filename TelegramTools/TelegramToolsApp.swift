import SwiftUI

@main
struct TelegramToolsApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
    }
}

final class AppState: ObservableObject {
    @Published var isConnected = false
    @Published var phoneNumber = ""
}
