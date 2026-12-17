import SwiftUI

struct TelegramAccount: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var phone: String
    var title: String
    var isSelected: Bool = true
}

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
    @Published var accounts: [TelegramAccount] = [] {
        didSet { saveAccounts() }
    }

    private let accountsKey = "telegram.tools.accounts.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: accountsKey),
           let saved = try? JSONDecoder().decode([TelegramAccount].self, from: data) {
            accounts = saved
        }
    }

    var selectedAccounts: [TelegramAccount] {
        accounts.filter(\.isSelected)
    }

    func addAccount(phone: String) {
        let digits = phone.filter(\.isNumber)
        guard !digits.isEmpty, !accounts.contains(where: { $0.phone == digits }) else { return }
        accounts.append(TelegramAccount(phone: digits, title: "+\(digits)"))
    }

    func toggleAccount(_ id: UUID, selected: Bool) {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        accounts[index].isSelected = selected
    }

    func removeAccount(_ id: UUID) {
        accounts.removeAll { $0.id == id }
    }

    private func saveAccounts() {
        guard let data = try? JSONEncoder().encode(accounts) else { return }
        UserDefaults.standard.set(data, forKey: accountsKey)
    }
}
