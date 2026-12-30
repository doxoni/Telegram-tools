import Foundation
import Security

enum AIProviderKind: String, CaseIterable, Identifiable {
    case openRouter = "OpenRouter"
    case nixory = "Nixory"
    var id: String { rawValue }
    var baseURL: String {
        switch self {
        case .openRouter: return "https://openrouter.ai/api/v1"
        case .nixory: return "https://nixoryabuse.eu.cc/v1"
        }
    }
    var defaultModel: String {
        switch self {
        case .openRouter: return "openrouter/free"
        case .nixory: return "claude-haiku-5-5:beta"
        }
    }
    var models: [String] {
        switch self {
        case .openRouter: return ["openrouter/free", "openai/gpt-4o-mini", "google/gemini-2.0-flash-001"]
        case .nixory: return ["claude-haiku-5-5:beta", "gemini-3.8-flash:beta", "deepseek-v4.1-flash-1214", "claude-haiku-5-5:delta", "gpt-6-luna:delta", "deepseek-v4.1-flash:delta"]
        }
    }
}

final class AISettings: ObservableObject {
    @Published var provider: AIProviderKind { didSet { save() } }
    @Published var model: String { didSet { save() } }
    @Published var openRouterKey: String { didSet { KeychainStore.set(openRouterKey, key: "ai.openrouter.key") } }
    @Published var nixoryKey: String { didSet { KeychainStore.set(nixoryKey, key: "ai.nixory.key") } }

    init() {
        let savedProvider = AIProviderKind(rawValue: UserDefaults.standard.string(forKey: "ai.provider") ?? "") ?? .nixory
        provider = savedProvider
        model = UserDefaults.standard.string(forKey: "ai.model") ?? savedProvider.defaultModel
        openRouterKey = KeychainStore.get("ai.openrouter.key") ?? ""
        nixoryKey = KeychainStore.get("ai.nixory.key") ?? ""
    }

    var apiKey: String { provider == .nixory ? nixoryKey : openRouterKey }

    func setProvider(_ value: AIProviderKind) {
        provider = value
        if !value.models.contains(model) { model = value.defaultModel }
    }

    private func save() {
        UserDefaults.standard.set(provider.rawValue, forKey: "ai.provider")
        UserDefaults.standard.set(model, forKey: "ai.model")
    }
}

enum KeychainStore {
    static func set(_ value: String, key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query.merging([kSecValueData as String: data]) { _, new in new } as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

final class AIClient {
    private let settings: AISettings
    init(settings: AISettings) { self.settings = settings }

    func complete(_ prompt: String) async throws -> String {
        guard !settings.apiKey.isEmpty else { throw NSError(domain: "AI", code: 401, userInfo: [NSLocalizedDescriptionKey: "Добавь API-ключ выбранного провайдера"]) }
        let url = URL(string: settings.provider.baseURL + "/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(settings.apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["model": settings.model, "messages": [["role": "user", "content": prompt]]])
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 45
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw NSError(domain: "AI", code: 502, userInfo: [NSLocalizedDescriptionKey: "Провайдер вернул ошибку"]) }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let result = ((json?["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"] as? String ?? ""
        guard !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NSError(domain: "AI", code: 502, userInfo: [NSLocalizedDescriptionKey: "ИИ вернул пустой ответ. Попробуй ещё раз."])
        }
        return result
    }
}
